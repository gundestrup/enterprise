class FeedsController < ApplicationController
  before_action :authorize_admin, except: :index
  before_action :set_feed, only: %i[edit update destroy reposition]

  def index
    @feeds = Feed.all.load

    respond_to do |format|
      format.html
      format.any(:xml, :atom) do
        skip_session # the same for everybody, so no cookie
        # Readers revalidate every time and get 304 Not Modified when nothing
        # changed. ETag only: removing a feed would not move a Last-Modified date.
        render layout: false if stale?(etag: @feeds, public: true, cache_control: { no_cache: true })
      end
    end
  end

  def new
    @feed = Feed.new
  end

  def edit
  end

  def create
    @feed = Feed.new(feed_params)

    if @feed.save
      redirect_to feeds_path, notice: default_flash_message(:create, Feed)
    else
      render_invalid :new, @feed
    end
  end

  def update
    if @feed.update(feed_params)
      redirect_to feeds_path, status: :see_other, notice: default_flash_message(:update, Feed)
    else
      render_invalid :edit, @feed
    end
  end

  def destroy
    @feed.destroy
    redirect_back_or_to feeds_path, status: :see_other, notice: default_flash_message(:destroy, Feed)
  end

  def reposition
    if (position = new_position) && @feed.update(position:)
      redirect_to feeds_path, status: :see_other, notice: t("flash.feed.reposition.notice")
    else
      redirect_to feeds_path, status: :see_other, alert: t("flash.feed.reposition.alert")
    end
  end

  private

  def set_feed
    @feed = Feed.find(params[:id])
  end

  def new_position
    case params[:position]
    when "top" then :first
    when "bottom" then :last
    when "higher" then @feed.prior_position&.then { { before: it } }
    when "lower" then @feed.subsequent_position&.then { { after: it } }
    end
  end

  def feed_params
    params.expect(feed: [ :name, :description, :link ])
  end
end
