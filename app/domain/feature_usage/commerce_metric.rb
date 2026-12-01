# Commerce page views, and how often each section's results were generated,
# per campaign. A generation is a request with two distinct systems chosen,
# counted against the tab on screen when the form was submitted: picking a
# system, pressing a section's button, re-surveying the market or rolling trade
# prices. Every section is calculated on each such request, but only the one on
# screen was looked at.
class FeatureUsage::CommerceMetric < FeatureUsage::TableMetric
  VIEWED_EVENT = 'Viewed commerce'

  SECTION_EVENTS = {
    'passage' => 'Generated commerce passage',
    'freight' => 'Generated commerce freight',
    'mail' => 'Generated commerce mail',
    'trade' => 'Generated commerce trade'
  }.freeze

  def title
    'Commerce'
  end

  def columns
    @columns ||= [
      FeatureUsage::Column.new(key: :commerce_views, label: 'Views', event: VIEWED_EVENT),
      FeatureUsage::Column.new(key: :commerce_passage, label: 'Passage', event: SECTION_EVENTS.fetch('passage')),
      FeatureUsage::Column.new(key: :commerce_freight, label: 'Freight', event: SECTION_EVENTS.fetch('freight')),
      FeatureUsage::Column.new(key: :commerce_mail, label: 'Mail', event: SECTION_EVENTS.fetch('mail')),
      FeatureUsage::Column.new(key: :commerce_trade, label: 'Trade', event: SECTION_EVENTS.fetch('trade'))
    ]
  end
end
