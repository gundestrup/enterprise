<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet version="1.0"
                xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
                xmlns:atom="http://www.w3.org/2005/Atom"
                xmlns:dc="http://purl.org/dc/elements/1.1/">

  <xsl:output method="html" encoding="UTF-8"/>

  <!-- RSS template -->
  <xsl:template match="rss">
    <html>
      <head>
        <title><xsl:value-of select="channel/title"/></title>
        <style type="text/css">
          body { font-family: Arial, sans-serif; margin: 2em; background: var(--color-background); }
          h1 { font-size: 2em; margin-bottom: 0.5em; }
          h2 { font-size: 1.2em; margin-top: 1em; }
          .pubdate { color: var(--color-foreground-muted); font-size: 0.85em; }
          .item { background: var(--color-background); padding: 1em; margin-bottom: 1em; border-radius: 5px; box-shadow: 0 1px 3px var(--color-foreground-muted);}
          a { color: var(--color-primary); text-decoration: none; }
          a:hover { text-decoration: underline; }
        </style>
      </head>
      <body>
        <h1><xsl:value-of select="channel/title"/></h1>
        <p><xsl:value-of select="channel/description"/></p>
        <hr/>
        <xsl:for-each select="channel/item">
          <div class="item">
            <h2><a href="{link}"><xsl:value-of select="title"/></a></h2>
            <p class="pubdate"><xsl:value-of select="pubDate"/></p>
            <div>
              <xsl:value-of select="description" disable-output-escaping="yes"/>
            </div>
          </div>
        </xsl:for-each>
      </body>
    </html>
  </xsl:template>

  <!-- Atom template -->
  <xsl:template match="atom:feed">
    <html>
      <head>
        <title><xsl:value-of select="atom:title"/></title>
        <style type="text/css">
          body { font-family: Arial, sans-serif; margin: 2em; background: var(--color-background); }
          h1 { font-size: 2em; margin-bottom: 0.5em; }
          h2 { font-size: 1.2em; margin-top: 1em; }
          .updated { color: var(--color-foreground-muted); font-size: 0.85em; }
          .entry { background: var(--color-background); padding: 1em; margin-bottom: 1em; border-radius: 5px; box-shadow: 0 1px 3px var(--background-secondary);}
          a { color: var(--color-primary); text-decoration: none; }
          a:hover { text-decoration: underline; }
        </style>
      </head>
      <body>
        <h1><xsl:value-of select="atom:title"/></h1>
        <p><xsl:value-of select="atom:subtitle"/></p>
        <hr/>
        <xsl:for-each select="atom:entry">
          <div class="entry">
            <h2><a href="{atom:link/@href}"><xsl:value-of select="atom:title"/></a></h2>
            <p class="updated"><xsl:value-of select="atom:published"/> | <xsl:value-of select="atom:updated"/></p>
            <xsl:if test="atom:author">
              <p>Author: <xsl:value-of select="atom:author/atom:name"/></p>
            </xsl:if>
            <div>
              <xsl:value-of select="atom:content" disable-output-escaping="yes"/>
            </div>
          </div>
        </xsl:for-each>
      </body>
    </html>
  </xsl:template>

</xsl:stylesheet>
