xml.instruct!
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  [ root_url, categories_url, ingredients_url ].each do |url|
    xml.url { xml.loc url }
  end
  @records.each do |record|
    xml.url do
      xml.loc polymorphic_url(record)
      xml.lastmod record.updated_at.to_date.iso8601 if record.updated_at
    end
  end
end
