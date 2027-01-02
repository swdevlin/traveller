require 'test_helper'

class DeepnightSourceRebuilderTest < ActiveSupport::TestCase
  SOURCE = <<~YAML
    name: Testing
    abbreviation: Test
    X: -90
    Y: -90
    unusualChance: 1
    defaultSI: 3
    subsectors:
      - name: Test A
        type: LOW
        index: A
        required:
          - x: 3
            y: 6
            name: Old
            primary:
              type: G7
              bodies:
                - empty
                - uwp: Small Gas Giant
          - x: 4
            y: 6
            name: Steady
            primary:
              type: K5
      - name: Test B
        type: SPARSE
        index: B
    regions:
      - Label: Nebula
        hexes:
          - 2614
          - 0535
  YAML

  setup do
    @directory = Pathname(Dir.mktmpdir)
    @path = @directory.join('-90_-90.yaml')
    @path.write(SOURCE)
  end

  teardown { FileUtils.remove_entry(@directory) }

  test 'an unchanged campaign leaves the file byte for byte the same' do
    result = rebuild(configs)

    assert_empty result.changed
    assert_equal SOURCE, @path.read
  end

  test 'only the corrected lines change' do
    builds = configs
    builds['A']['required'][0]['name'] = 'New'

    result = rebuild(builds)

    assert_equal ['Testing A: required'], result.changed
    before = SOURCE.lines
    after = @path.read.lines
    assert_includes after, "        name: New\n"
    assert_equal builds, configs
    assert_includes after, "          type: K5\n"
    assert_equal before.last(4), after.last(4)
  end

  test 'a sector default that one build goes without is moved into the others' do
    builds = configs
    builds['B'].delete('defaultSI')

    rebuild(builds)

    assert_not YAML.safe_load_file(@path).key?('defaultSI')
    assert_equal builds, configs
  end

  test 'names come from the campaign' do
    rebuild(configs, names: { 'B' => 'Beta' })

    assert_equal 'Beta', YAML.safe_load_file(@path)['subsectors'][1]['name']
  end

  test 'a subsector without a build is kept from the source' do
    result = rebuild(configs.merge('B' => nil))

    assert_equal ['Testing B'], result.kept
    assert_equal SOURCE, @path.read
  end

  test 'an invalid build is reported and kept from the source' do
    builds = configs
    builds['A']['type'] = 'LOTS'

    result = rebuild(builds)

    assert_equal 1, result.invalid.size
    assert_match(/\ATesting A: .*type/, result.invalid.first)
    assert_equal SOURCE, @path.read
  end

  test 'worlds with codes above F survive' do
    builds = configs
    builds['A']['required'][0]['primary']['bodies'][1]['uwp'] = 'XDG9000-0'

    rebuild(builds)

    assert_equal builds, configs
  end

  test 'a star without a class is given the default one' do
    builds = configs
    builds['A']['required'][1]['primary'].delete('class')

    assert_empty rebuild(builds).changed
  end

  test 'nothing is written unless asked' do
    builds = configs
    builds['B']['type'] = 'DENSE'

    assert_equal ['Testing B: type'], rebuild(builds, write: false).changed
    assert_equal SOURCE, @path.read
  end

  private

  def configs
    data = YAML.safe_load_file(@path)
    { 'A' => Subsector.new(x: 1, y: 1).deepnight_config(data), 'B' => Subsector.new(x: 2, y: 1).deepnight_config(data) }
  end

  def rebuild(builds, names: {}, write: true)
    subsectors = builds.map do |index, config|
      { 'index' => index, 'name' => names.fetch(index, "Test #{index}"), 'build' => config && YAML.dump(config) }
    end
    sector = { 'x' => -90, 'y' => -90, 'name' => 'Testing', 'abbreviation' => 'Test', 'subsectors' => subsectors }
    DeepnightSourceRebuilder.new({ 'sectors' => [sector] }, directory: @directory).call(write: write)
  end
end
