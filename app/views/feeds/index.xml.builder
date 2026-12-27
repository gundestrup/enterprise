xml.instruct! :xml, version: "1.0", encoding: "UTF-8"
# XSLT stylesheet
xml.instruct! "xml-stylesheet", type: "text/xsl", href: asset_path("feeds.xsl")

xml.rss :version => "2.0",
  "xmlns:atom"    => "http://www.w3.org/2005/Atom",
  "xmlns:content" => "http://purl.org/rss/1.0/modules/content/",
  "xmlns:dc"      => "http://purl.org/dc/elements/1.1/" do
  xml.channel do
    xml.title "NCC-1701-D Feed"
    xml.description "Latest updates from NCC-1701-D Enterprise"
    xml.link root_url
    xml.language "en"

    xml.pubDate(@feeds.minimum(:created_at)&.rfc822 || Time.current.rfc822)
    xml.lastBuildDate(@feeds.maximum(:updated_at)&.rfc822 || Time.current.rfc822)

    xml.generator "Ruby on Rails 7"

    # Self-link matcher altid den URL, som klienten bruger
    xml.atom :link, href: request.original_url, rel: "self", type: "application/rss+xml"

    @feeds.each do |feed|
      xml.item do
        xml.title feed.name
        xml.description truncate(strip_tags(feed.description), length: 200)

        # Full content wrapped in CDATA
        xml.tag!("content:encoded") do
          xml.cdata!(feed.description)
        end

        xml.pubDate feed.created_at.rfc822
        xml.link feed.link.presence || feed_url(feed)
        xml.guid (feed.link.presence || feed_url(feed)), isPermaLink: true
      end
    end
  end
end
