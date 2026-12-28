namespace :db do
  desc "Fill an empty database from the original program's (IMPORT_FILE in .env.local; DRY_RUN=1 changes nothing, OWNER=email owns the recipes)"
  task :import_original do
    ENV["SEED_LANGUAGE"] = "none" # a database made here must stay empty
    Rake::Task["db:prepare"].invoke
    Rake::Task["environment"].invoke
    email = ENV["OWNER"].presence
    dry_run = ENV["DRY_RUN"] == "1"
    result = nil
    ApplicationRecord.transaction(requires_new: true) do
      owner = email && (User.find_by(email: email) || User.create!(email: email, name: email.split("@").first,
        password: (dry_run || !$stdin.tty?) ? SecureRandom.base58(24) : $stdin.getpass("New password for #{email}: "),
        role: :admin, confirmed_at: Time.current))
      result = OriginalImport.new(OriginalImport.file).call(owner:, dry_run:)
      # A dry run also removes the owner created above.
      raise ActiveRecord::Rollback if dry_run
    end
    puts "Dry run, nothing saved." if dry_run
    result[:counts].each { |name, count| puts "#{count.to_s.rjust(6)}  #{name}" }
    result[:warnings].each { puts "  #{it}" }
  rescue ArgumentError => error
    abort error.message
  end

  desc "Set a user's password, asked for on the terminal (EMAIL=address)"
  task set_password: :environment do
    user = User.find_by!(email: ENV.fetch("EMAIL"))
    # Works without a mail server, and whoever runs this knows.
    user.skip_password_change_notification!
    user.update!(password: $stdin.getpass("New password for #{user.email}: "))
    puts "Password changed."
  end
end
