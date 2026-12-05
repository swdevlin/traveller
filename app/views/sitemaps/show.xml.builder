xml.instruct! :xml, version: '1.0', encoding: 'UTF-8'
xml.urlset xmlns: 'http://www.sitemaps.org/schemas/sitemap/0.9' do
  [
    [root_url, '1.0'],
    [subsector_generator_url, '0.9'],
    [help_url, '0.6'],
    [deltas_url, '0.5'],
    [api_docs_url, '0.4'],
    [fairuse_url, '0.2']
  ].each do |loc, priority|
    xml.url do
      xml.loc loc
      xml.priority priority
    end
  end

  @help_pages.each do |page|
    xml.url do
      xml.loc help_page_url(page)
      xml.priority '0.5'
    end
  end
end
