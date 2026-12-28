namespace :maintenance do
  desc "Repair all counter caches"
  task update_counters: :environment do
    Admin::Maintenance.update_counters
    puts "Counter caches updated."
  end

  desc "Permanently delete records soft-deleted over 30 days ago, and accounts not confirmed in 31 days"
  task cleanup_old_deletions: :environment do
    Admin::Cleanup.call.each { |name, count| puts "Removed #{count} old #{name}" }
  end

  namespace :regenerate_slugs do
    desc "Regenerate all slugs"
    task all: :environment do
      Admin::Maintenance.regenerate_slugs
    end

    %w[category recipe ingredient unit].each do |name|
      desc "Regenerate #{name} slugs"
      task name => :environment do
        Admin::Maintenance.regenerate_slugs([ name.classify.constantize ])
      end
    end
  end
end
