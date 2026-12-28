namespace :db do
  desc "Back up the database to storage/backups (runs before every deploy)"
  task backup: :environment do
    path = DatabaseBackup.create
    puts path ? "Backed up the database to #{path} (#{path.size / 1024} KB)." : "No database yet, nothing to back up."
  end

  desc "Copy the whole database to a file (TO=path, default storage/dumps). It holds real data: keep it out of git"
  task dump: :environment do
    path = DatabaseBackup.dump(to: ENV.fetch("TO") { "storage/dumps/enterprise-#{Rails.env}-#{Time.current.strftime('%Y%m%d-%H%M%S')}.sqlite3" })
    puts "Wrote #{path} (real data, readable by you only)."
  end
end
