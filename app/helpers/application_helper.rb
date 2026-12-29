# frozen_string_literal: true

module ApplicationHelper
  # Changes with any recipe, so a cached fragment that shows recipes expires.
  def recipes_cache_version
    @recipes_cache_version ||= Recipe.unscoped.maximum(:updated_at)&.utc&.to_fs(:usec)
  end

  # The recipes that use +ingredient+, with their descriptions. Call it inside the
  # cached part: the first call loads them for every ingredient on the page, and
  # a page from the cache makes none.
  def recipes_using(ingredient)
    @recipes_using_loaded ||= ActiveRecord::Associations::Preloader.new(
      records: @ingredients.to_a | [ ingredient ], associations: { recipes: :rich_text_description }
    ).call
    ingredient.recipes
  end

  # Renders the block and allows the inline scripts in its output by hash, which
  # needs no nonce. Pages cached for visitors have none. Wrap every inline
  # script in the layout in this.
  # @return [String] the rendered block
  def hashed_inline_scripts(&block)
    html = capture(&block)
    hashes = html.scan(%r{<script\b[^>]*>(.*?)</script[^>]*>}mi).flatten.map { "'sha256-#{Digest::SHA256.base64digest(it)}'" }
    policy = request.content_security_policy&.clone
    if policy && hashes.any?
      policy.script_src(*policy.directives["script-src"], *hashes)
      request.content_security_policy = policy
    end
    html
  end

  # Returns a collection of active units for dropdowns
  def active_units
    @active_units ||= Unit.active
  end

  # Returns a collection of active categories for dropdowns
  def active_categories
    @active_categories ||= Category.active
  end

  # Returns a collection of active ingredients for dropdowns
  def active_ingredients
    @active_ingredients ||= Ingredient.active
  end

  # Names the browser tab after the page's heading.
  # @return [String] the title, to print in the heading
  def page_title(title)
    content_for(:title, title)
    title
  end

  FLASH_STYLES = {
    "notice" => [ "is-success", "check-circle-2" ],
    "success" => [ "is-success", "check-circle-2" ],
    "alert" => [ "is-danger", "alert-circle" ],
    "danger" => [ "is-danger", "alert-circle" ],
    "warning" => [ "is-warning", "alert-triangle" ]
  }.freeze

  # @return [Array(String, String)] Bulma colour and icon for a flash type
  def flash_style(flash_type)
    FLASH_STYLES.fetch(flash_type.to_s, [ "is-info", "info" ])
  end

  def auto_feed_links_with_styles(feeds = {})
    links = feeds.map do |format, url|
      tag(:link,
        :rel => "alternate",
        :type => ((format == :rss) ? "application/rss+xml" : "application/atom+xml"),
        :title => t("feeds.feed_title", kind: format.to_s.upcase),
        :href => url,
        "data-stylesheet" => asset_path("feeds.xsl"))
    end
    safe_join(links, "\n")
  end

  # Returns CSS classes for navigation links with active state
  def nav_link_class(controller_names)
    Array(controller_names).include?(controller_name) ? "navbar-item is-active" : "navbar-item"
  end

  # Action button icons; the labels and tooltips are in config/locales (buttons.*)
  # The flag file of each language the language switch offers.
  LOCALE_FLAGS = { en: "flags/gb.svg", da: "flags/dk.svg" }.freeze

  def locale_flag(locale)
    LOCALE_FLAGS.fetch(locale)
  end

  BUTTON_ACTIONS = {
    edit: { icon: "square-pen" },
    back: { icon: "arrow-left" },
    save: { icon: "save" },
    delete: { icon: "trash-2" },
    cancel: { icon: "x" },
    add: { icon: "plus" },
    view: { icon: "eye" },
    move_up: { icon: "arrow-up" },
    move_down: { icon: "arrow-down" },
    move_top: { icon: "chevrons-up" },
    move_bottom: { icon: "chevrons-down" },
    make_admin: { icon: "user-plus" },
    remove_admin: { icon: "user-minus" },
    restore: { icon: "history" },
    permanent_delete: { icon: "trash-2" }
  }.freeze

  BUTTON_VARIANT_CLASSES = {
    table_icon: { base: "button is-small", danger: "is-danger is-outlined", success: "is-success is-outlined" },
    headline: { base: "button", primary: "is-primary" },
    form_action: { base: "button", primary: "is-primary", danger: "is-danger" }
  }.freeze

  # Standardized action button helper with consistent icons, tooltips, and ARIA.
  # Without +method+ it is a link; with one it is a form (+button_to+).
  #
  # @param action [Symbol] Action type (:edit, :back, :save, :delete, :cancel, :add, :view)
  # @param url [String] URL for the button
  # @param variant [Symbol] Button style variant (:table_icon, :headline, :form_action)
  # @param label [String, nil] Optional label override (defaults to action's label)
  # @param tooltip [String, nil] Optional tooltip override (defaults to action's tooltip)
  # @param method [Symbol, nil] HTTP method (:get, :post, :patch, :put, :delete)
  # @param confirm [String, nil] Confirmation message for destructive actions
  # @param color [Symbol] Color variant for form_action (:primary, :secondary, :danger)
  # @return [String] HTML for the link or form
  #
  # Examples:
  #   action_button(:edit, edit_path(@item), variant: :table_icon)
  #   action_button(:back, items_path, variant: :headline, label: 'Back to List')
  #   action_button(:delete, @item, method: :delete, confirm: 'Are you sure?', color: :danger)
  #
  def action_button(action, url = nil, **opts)
    action_config = BUTTON_ACTIONS[action]
    raise ArgumentError, "Unknown action: #{action}" unless action_config

    # Options are pulled from opts so callers keep the same keyword API.
    label = opts.delete(:label) || t("buttons.#{action}.label")
    tooltip = opts.delete(:tooltip) || t("buttons.#{action}.tooltip")
    variant = opts.delete(:variant) || :table_icon
    color = opts.delete(:color) || :primary
    method = opts.delete(:method)
    confirm = opts.delete(:confirm)

    data = opts.delete(:data) || {}
    data[:turbo_confirm] = confirm if confirm

    html_opts = {
      class: action_button_classes(variant, color),
      "aria-label": tooltip,
      title: tooltip
    }.merge(opts)
    content = action_button_content(action_config[:icon], variant, label)

    if method && method != :get
      button_to(url, method: method, form: { data: data }, **html_opts) { content }
    else
      link_to(content, url, html_opts.merge(data: data))
    end
  end

  # Builds the icon (and label) markup for action_button.
  def action_button_content(icon_name, variant, label)
    icon = content_tag(:span, lucide_icon(icon_name, class: "icon-sm"), class: "icon is-small")
    return icon if variant == :table_icon

    safe_join([ icon, content_tag(:span, label) ])
  end

  # Maps an action_button variant+color to its Bulma classes.
  def action_button_classes(variant, color)
    classes = BUTTON_VARIANT_CLASSES[variant]
    raise ArgumentError, "Unknown variant: #{variant}" unless classes

    [ classes[:base], classes[color] ].compact.join(" ")
  end
end
