# app/views/feeds/index.atom.builder

xml.instruct! :xml, version: "1.0", encoding: "UTF-8"
# XSLT stylesheet
xml.instruct! "xml-stylesheet", type: "text/xsl", href: asset_path("feeds.xsl")

xml.feed xmlns: "http://www.w3.org/2005/Atom" do
  # Feed title, subtitle og links
  xml.title "NCC-1701-D Feed"
  xml.subtitle "Latest updates from NCC-1701-D Enterprise"
  xml.link href: root_url
  xml.link href: request.original_url, rel: "self"
  xml.updated (@feeds.maximum(:updated_at) || Time.current).iso8601
  xml.id root_url
  xml.author { xml.name "NCC-1701-D" }

  @feeds.each do |feed|
    xml.entry do
      xml.title feed.name
      xml.link href: feed.link.presence || feed_url(feed)
      xml.id(feed.link.presence || feed_url(feed))
      xml.updated feed.updated_at.iso8601
      xml.published feed.created_at.iso8601

      xml.content type: "html" do
        xml.cdata! feed.description
      end
    end
  end
end
