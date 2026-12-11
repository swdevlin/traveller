# frozen_string_literal: true

# The page every handout is printed on: the system overview (StarSystemHandout) and the survey forms (through
# SurveyFormLayout). It sets up the paper and the theme's colours, draws the title block across the top, and supplies
# the primitives the rest of a handout is drawn with.
#
# The title block is the campaign and the handout's title in a small accent line, with eyebrow_right at the right of it
# if there is one; the handout's name in large type; the location line, muted, under that; and an accent rule under all
# of it. At the right, the header profile (such as the main world's UWP) over the allegiance, which is on the location
# line's baseline.
#
# The footer, under a rule, is the same on every handout, as on a set of the service's forms: the campaign's scout
# service's name at the left, then the survey dates, left blank to be written in, and the form's number at the right.
#
# A handout including this defines MARGIN, sets @campaign, @width, @height and @colours (see paper_size and
# colours_for), and supplies:
#   eyebrow_title   the handout's title, after the campaign's name in the line at the top
#   heading_name    the large name under it
#   location_line   the muted line under that
#   form_number     the form's number, at the right of the footer
# and may supply:
#   eyebrow_right          a line at the right of the eyebrow
#   header_profile         [label, value] at the right of the name, such as ['UWP/SAH', 'B42357B-B']
#   allegiance             the Allegiance printed at the right of the location line (by default, @system's)
#   compose_header_extras  more of the title block, drawn before its rule (such as a travel advisory)
#   header_height          the title block's height, to its rule, if more than HEADER_HEIGHT
#   compose_footer_extras  more of the footer, given the footer rule's y (such as a note of what was left out)
#   default_text_size      the size of text drawn without one
module HandoutLayout
  # [width, height] in millimetres, landscape.
  PAPER_SIZES = { 'letter' => [279.4, 215.9], 'a4' => [297.0, 210.0] }.freeze
  # The fixed colours; the accent and its tints come from the viewer's theme (HandoutPalette).
  BASE_COLOURS = { ink: '#1b2733', muted: '#5b6b7a' }.freeze
  PLAYER_NOTES_TITLE = 'Port briefing'

  HEADER_HEIGHT = 21.0
  EYEBROW_SIZE = 2.0
  EYEBROW_SPACING = 0.3
  NAME_MAX_SIZE = 8.5
  LOCATION_SIZE = 2.4
  PROFILE_LABEL_SIZE = 1.8
  PROFILE_VALUE_SIZE = 5.0
  HEADER_RULE_HEIGHT = 0.7
  DEFAULT_TEXT_SIZE = 2.3

  RULE_WIDTH = 0.25
  ROW_RULE_WIDTH = 0.15

  # The room the footer takes above the bottom margin; the page's content stays above it.
  FOOTER_HEIGHT = 7.0
  FOOTER_DATES = ['INITIAL SURVEY', 'LAST UPDATED'].freeze
  FOOTER_SIZE = 1.6
  FOOTER_SPACING = 0.25
  FOOTER_GAP = 2.0
  FOOTER_SECTION_GAP = 8.0
  # How wide the space to write each date in is, and how far below the footer's text it is ruled, in millimetres.
  FOOTER_DATE_WIDTH = 24.0
  FOOTER_RULE_DROP = 0.5
  # How far the footer's rule is above its text.
  FOOTER_RULE_RISE = 4.0

  private

  def margin = self.class::MARGIN

  def content_width = @width - (2 * margin)

  # [width, height] of the campaign's paper, landscape.
  def paper_size(campaign)
    PAPER_SIZES.fetch(campaign.handout_paper_size_or_default) { PAPER_SIZES.fetch('letter') }
  end

  # The campaign's scout service, as printed on its forms.
  def scout_service_name = @campaign.scout_service_name_or_default.upcase
  def scout_service_abbreviation = @campaign.scout_service_abbreviation_or_default.upcase

  def colours_for(theme)
    BASE_COLOURS.merge(HandoutPalette.for(theme))
  end

  # ---- title block ---------------------------------------------------------------------------

  # Returns the y of the bottom of the title block, under its rule.
  def compose_title_block(top)
    right = @width - margin
    name = heading_name.upcase
    name_size = [NAME_MAX_SIZE, (content_width * 0.5) / (name.length * 0.85)].min

    @items << text(margin, top + 2.4, "#{@campaign.name} // #{eyebrow_title}".upcase, size: EYEBROW_SIZE,
                                                                                       fill: :accent,
                                                                                       spacing: EYEBROW_SPACING)
    if eyebrow_right
      @items << text(right, top + 2.4, eyebrow_right, size: EYEBROW_SIZE, fill: :accent, weight: 'bold',
                                                      anchor: 'end', spacing: EYEBROW_SPACING)
    end
    @items << text(margin, top + 12.0, name, size: name_size, font: :display, weight: 'bold')
    @items << text(margin, top + 17.5, location_line, size: LOCATION_SIZE, fill: :muted)
    compose_header_profile(top, right)
    if allegiance_name
      @items << text(right, top + 17.5, allegiance_name, size: LOCATION_SIZE, fill: :muted, anchor: 'end')
    end
    compose_header_extras(top, right)
    @items << rect(margin, top + header_height - 1.0, content_width, HEADER_RULE_HEIGHT, fill: :accent)
    top + header_height
  end

  def compose_header_profile(top, right)
    label, value = header_profile
    return if value.blank?

    @items << text(right, top + 7.5, label, size: PROFILE_LABEL_SIZE, fill: :muted, anchor: 'end', spacing: 0.2)
    @items << text(right, top + 13.0, value, size: PROFILE_VALUE_SIZE, font: :display, weight: 'bold',
                                             anchor: 'end')
  end

  def eyebrow_right = nil
  def header_profile = nil
  def compose_header_extras(_top, _right) = nil
  def header_height = HEADER_HEIGHT

  # One the players do not know of is left off, since the handouts are for them.
  def allegiance_name
    allegiance.name if allegiance&.known?
  end

  def allegiance = @system&.allegiance

  # ---- footer --------------------------------------------------------------------------------

  def compose_footer
    base = @height - margin - FOOTER_RULE_DROP - ROW_RULE_WIDTH
    rule = base - FOOTER_RULE_RISE
    @items << rect(margin, rule, content_width, RULE_WIDTH, fill: :rule)
    @items << text(margin, base, scout_service_name, size: FOOTER_SIZE, fill: :muted, spacing: FOOTER_SPACING)
    x = margin + footer_text_width(scout_service_name) + FOOTER_SECTION_GAP
    FOOTER_DATES.each do |label|
      @items << text(x, base, label, size: FOOTER_SIZE, fill: :muted, spacing: FOOTER_SPACING)
      x += footer_text_width(label) + FOOTER_GAP
      @items << rect(x, base + FOOTER_RULE_DROP, FOOTER_DATE_WIDTH, ROW_RULE_WIDTH, fill: :muted)
      x += FOOTER_DATE_WIDTH + FOOTER_GAP + FOOTER_GAP
    end
    @items << text(@width - margin, base, form_number, size: FOOTER_SIZE, fill: :muted, anchor: 'end',
                                                       spacing: FOOTER_SPACING)
    compose_footer_extras(rule)
  end

  def compose_footer_extras(_rule) = nil

  def footer_text_width(label) = label.length * ((FOOTER_SIZE * SvgMarkdownLayout::CHAR_RATIO) + FOOTER_SPACING)

  # ---- primitives ----------------------------------------------------------------------------

  def default_text_size = DEFAULT_TEXT_SIZE

  def text(x, y, string, size: default_text_size, font: :mono, fill: :ink, weight: nil, italic: false, strike: false,
           underline: false, anchor: 'start', spacing: nil)
    HandoutCanvas::Text.new(x: x, y: y, size: size, text: string.to_s, font: font, fill: colour_for(fill),
                            weight: weight, italic: italic, strike: strike, underline: underline, anchor: anchor,
                            spacing: spacing)
  end

  def rect(x, y, rect_width, rect_height, fill: nil, stroke: nil, stroke_width: nil)
    HandoutCanvas::Rect.new(x: x, y: y, width: rect_width, height: rect_height, fill: fill && colour_for(fill),
                            stroke: stroke && colour_for(stroke), stroke_width: stroke_width)
  end

  # A theme colour name, or a hex colour used as it is.
  def colour_for(colour)
    colour.is_a?(String) ? colour : @colours.fetch(colour)
  end

  def char_width(size) = size * SvgMarkdownLayout::CHAR_RATIO
end
