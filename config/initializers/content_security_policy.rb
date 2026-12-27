# Scripts must come from this app or carry the nonce. Alpine runs in its CSP
# build, so no 'unsafe-eval' is needed.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.script_src      :self
    # Trix, Turbo and Alpine set element styles at runtime.
    policy.style_src       :self, :unsafe_inline
    policy.img_src         :self, :https, :data, :blob
    policy.font_src        :self, :data
    policy.connect_src     :self
    policy.object_src      :none
    policy.base_uri        :self
    policy.form_action     :self
    policy.frame_ancestors :self
  end

  # Kept per session so Turbo Drive can keep running nonced scripts. A page
  # cached for visitors has no session, so it has no nonce: its inline scripts
  # are allowed by hash instead (see ApplicationHelper#hashed_inline_scripts).
  config.content_security_policy_nonce_generator = lambda { |request|
    request.session[:csp_nonce] ||= SecureRandom.base64(16) unless request.session_options[:skip]
  }
  config.content_security_policy_nonce_directives = %w[script-src]
end
