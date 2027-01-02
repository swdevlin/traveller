# frozen_string_literal: true

# Rewrites the Deepnight sector source files so that they give the builds held by a corrected campaign, as exported by
# script/export_subsector_builds.rb. What a campaign does not hold (map regions, subsectors with no build or an
# invalid one, sectors that are missing from it) is kept from the files. Nothing is written unless every rebuilt file
# gives the campaign's builds when it is loaded again.
class DeepnightSourceRebuilder
  class Mismatch < StandardError; end

  Result = Data.define(:changed, :kept, :invalid, :missing_sectors, :unknown_sectors)

  DIRECTORY = Rails.root.join('db', 'data', 'sector_defaults')
  SECTOR_DEFAULTS = %w[unusualChance defaultSI populated].freeze
  INDENT = '  '

  def initialize(export, directory: DIRECTORY)
    @sectors = export.fetch('sectors').index_by { |sector| [sector['x'], sector['y']] }
    @directory = Pathname(directory)
    @changed = []
    @kept = []
    @invalid = []
    @errors = []
  end

  def call(write: false)
    files = @directory.glob('*.yaml').sort.index_with { |path| YAML.safe_load_file(path) }
    rebuilt = files.filter_map { |path, data| [path, rebuild(data)] if @sectors.key?(position(data)) }.to_h
    raise Mismatch, @errors.join("\n") if @errors.any?

    rebuilt.each { |path, data| path.write(file_text(path, files[path], data)) if data != files[path] } if write
    positions = files.values.to_h { |data| [position(data), data['name']] }
    Result.new(
      changed: @changed, kept: @kept, invalid: @invalid,
      missing_sectors: positions.except(*@sectors.keys).values,
      unknown_sectors: @sectors.except(*positions.keys).values.pluck('name')
    )
  end

  private

  def position(data) = [data['X'], data['Y']]

  def rebuild(data)
    source = @sectors[position(data)]
    exported = source['subsectors'].index_by { |subsector| subsector['index'] }
    configs = data['subsectors'].to_h do |entry|
      [entry['index'], corrected_config(data, entry, exported[entry['index']])]
    end

    result = data.deep_dup
    result['name'] = source['name'].presence || data['name']
    result['abbreviation'] = source['abbreviation'].presence || data['abbreviation']
    note_change(data['name'], 'sector name or abbreviation') if result != data

    # A default applies to every subsector, so it can only stay if none of the builds go without it.
    dropped = SECTOR_DEFAULTS.select { |key| data[key].present? && configs.values.any? { |config| !config.key?(key) } }
    result = result.except(*dropped)
    result['subsectors'] = data['subsectors'].map do |entry|
      index = entry['index']
      rebuild_entry(data, entry, exported.dig(index, 'name'), configs[index], result)
    end
    verify(data['name'], result, configs)
    result
  end

  def corrected_config(data, entry, subsector)
    current = config_from(data, entry['index'])
    if subsector.nil? || subsector['build'].blank?
      @kept << "#{data['name']} #{entry['index']}"
      return current
    end

    config = YAML.safe_load(subsector['build'])
    errors = BuildConfigSchema.call(config).errors.to_h
    return tidy(config, entry['index']) if errors.empty?

    @invalid << "#{data['name']} #{entry['index']}: #{errors}"
    current
  rescue Psych::Exception, ArgumentError => e
    @invalid << "#{data['name']} #{entry['index']}: #{e.message}"
    current
  end

  def rebuild_entry(data, entry, name, config, header)
    current = config_from(data, entry['index'])
    differences = (config.keys | current.keys).reject { |key| config[key] == current[key] }
    differences << 'name' if name.present? && name != entry['name']
    note_change("#{data['name']} #{entry['index']}", differences.join(', ')) if differences.any?

    values = config.reject { |key, value| header[key].present? && header[key] == value && !entry.key?(key) }
    merged = keep_wording(entry.except('name', 'index'), current.slice(*entry.keys), values)
    merged = merged.merge('name' => name.presence || entry['name'], 'index' => entry['index'])
    merged.slice(*entry.keys, *merged.keys)
  end

  # Loading tidies the source (letter case, default star classes). Where the tidied source already matches, its
  # original wording is kept, so that only real corrections show up as changes.
  def keep_wording(original, tidied, correct)
    return original if tidied == correct

    if [original, tidied, correct].all?(Hash)
      correct.to_h { |key, value| [key, keep_wording(original[key], tidied[key], value)] }
    elsif [original, tidied, correct].all?(Array)
      correct.map { |value| (at = tidied.index(value)) ? original[at] : value }
    else
      correct
    end
  end

  def verify(sector_name, data, configs)
    reloaded = YAML.safe_load(to_yaml(data))
    configs.each do |index, config|
      next if config_from(reloaded, index) == config

      @errors << "#{sector_name} #{index}: the rebuilt source does not give the same build"
    end
  end

  # A build as loading it from a source file would leave it, such as with default star classes filled in.
  def tidy(config, index)
    config_from({ 'subsectors' => [config.merge('index' => index)] }, index)
  end

  def config_from(data, index)
    row, column = (index.ord - 'A'.ord).divmod(4)
    Subsector.new(x: column + 1, y: row + 1).deepnight_config(data)
  end

  def note_change(place, detail)
    @changed << "#{place}: #{detail}"
  end

  # Sections that have not changed are copied as they were written: hex numbers such as 0535 are read as octal, so
  # writing them out again would give a different number.
  def file_text(path, original, data)
    sections = path.read.split(/^(?=\S)/).index_by { |section| section[/\A[^:]+/] }
    data.map { |key, value| value == original[key] ? sections.fetch(key) : to_yaml({ key => value }) }.join
  end

  # Written by hand because Psych neither indents lists nor leaves "y" and "n" unquoted, as the source files do.
  def to_yaml(node, pad = '')
    if node.is_a?(Hash)
      node.map { |key, value| "#{pad}#{scalar(key)}:#{value_text(value, pad)}" }.join
    else
      node.map do |value|
        next "#{pad}- #{scalar(value)}\n" unless value.is_a?(Hash) && value.any?

        "#{pad}- #{to_yaml(value, pad + INDENT).delete_prefix(pad + INDENT)}"
      end.join
    end
  end

  def value_text(value, pad)
    return " #{scalar(value)}\n" unless (value.is_a?(Hash) || value.is_a?(Array)) && value.any?

    "\n#{to_yaml(value, pad + INDENT)}"
  end

  def scalar(value)
    return 'null' if value.nil?
    return value if value.to_s.match?(/\A[yn]\z/i)
    return value.to_json if value.is_a?(String) && value.include?("\n")

    YAML.dump(value, line_width: -1).sub(/\A--- ?/, '').sub(/\n(\.\.\.\n)?\z/, '')
  end
end
