namespace :db do
  # Runs an import with OWNER and DRY_RUN, and reports what it did.
  import = lambda do |&run|
    email = ENV["OWNER"].presence
    dry_run = ENV["DRY_RUN"] == "1"
    result = nil
    ApplicationRecord.transaction(requires_new: true) do
      owner = email && (User.find_by(email: email) || User.create!(email: email, name: email.split("@").first,
        password: (dry_run || !$stdin.tty?) ? SecureRandom.base58(24) : $stdin.getpass("New password for #{email}: "),
        role: :admin, confirmed_at: Time.current))
      result = run.call(owner:, dry_run:)
      # A dry run also removes the owner created above.
      raise ActiveRecord::Rollback if dry_run
    end
    puts "Dry run, nothing saved." if dry_run
    result[:counts].each { |name, count| puts "#{count.to_s.rjust(6)}  #{name}" }
    result[:warnings].each { puts "  #{it}" }
  end

  desc "Fill an empty SQLite database from an old MySQL one (MYSQL_URL=mysql2://user:password@host/database; for the original program OWNER=email owns the recipes and DRY_RUN=1 changes nothing)"
  task import_mysql: :environment do
    import.call { |**options| MysqlImport.call(ENV.fetch("MYSQL_URL"), **options) }
  end

  desc "Set a user's password, asked for on the terminal (EMAIL=address)"
  task set_password: :environment do
    user = User.find_by!(email: ENV.fetch("EMAIL"))
    user.update!(password: $stdin.getpass("New password for #{user.email}: "))
    puts "Password changed."
  end
end
