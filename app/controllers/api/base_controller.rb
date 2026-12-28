# frozen_string_literal: true

# What every version of the API shares. Programs send a key (ApiKey) in the header
# "Authorization: Bearer ..."; a session or a key in the address does not count. Actions
# must look records up with the rights of +current_user+, the key's owner.
module Api
  class BaseController < ActionController::API
    include Pagy::Method

    PER_PAGE = 50
    MAX_PER_PAGE = 100

    # The Content Security Policy would start a session for its nonce.
    before_action { request.session_options[:skip] = true }
    # Before the key is looked up, so that it also slows down guessing.
    rate_limit to: 120, within: 1.minute, scope: "api", with: -> { render_error :too_many_requests }
    before_action :authenticate_key

    rescue_from ActiveRecord::RecordNotFound, with: -> { render_error :not_found }

    private

    attr_reader :current_user

    def authenticate_key
      token = request.authorization.to_s[/\ABearer (\S+)\z/i, 1]
      @current_user = ApiKey.authenticate(token)&.user
      return if @current_user

      response.headers["WWW-Authenticate"] = "Bearer"
      render_error :unauthorized
    end

    def render_error(status)
      render json: { error: status }, status:
    end

    # One page of +records+, each turned into a hash by the block.
    def render_page(records, &)
      limit = params[:limit].present? ? params[:limit].to_i.clamp(1, MAX_PER_PAGE) : PER_PAGE
      page = [ params[:page].to_i, 1 ].max
      pagy, records = pagy(:offset, records, limit:, page:)
      render json: { data: records.map(&), page:, pages: pagy.last, count: pagy.count }
    end

    def search_term = params[:q].to_s
  end
end
