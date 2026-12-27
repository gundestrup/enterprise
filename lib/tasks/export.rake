namespace :db do
  desc "Back up the database to storage/backups (runs before every deploy)"
  task backup: :environment do
    path = DatabaseBackup.create
    puts path ? "Backed up the database to #{path} (#{path.size / 1024} KB)." : "No database yet, nothing to back up."
  end

  stamp = -> { Time.current.strftime("%Y%m%d-%H%M%S") }

  desc "Copy the whole database to a file (TO=path, default storage/dumps). It holds real data: keep it out of git"
  task dump: :environment do
    path = DumpAnonymizer.dump(to: ENV.fetch("TO") { "storage/dumps/enterprise-#{Rails.env}-#{stamp.call}.sqlite3" })
    puts "Wrote #{path} (real data, readable by you only)."
  end

  desc "Copy the database without personal data (TO=path, PASSWORD=for every user)"
  task dump_anonymized: :environment do
    password = ENV["PASSWORD"].presence || SecureRandom.base58(16)
    path = DumpAnonymizer.dump(to: ENV.fetch("TO") { "storage/dumps/enterprise-anonymized-#{stamp.call}.sqlite3" })
    people = DumpAnonymizer.anonymize(path, password: password)
    puts "Wrote #{path}. The users are now:"
    people.each { |name, email| puts "  #{name}: #{email}" }
    puts "Password for all users: #{password}" if ENV["PASSWORD"].blank?
  end
end
