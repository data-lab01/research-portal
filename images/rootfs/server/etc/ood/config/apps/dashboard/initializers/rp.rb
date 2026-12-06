# Research Computing Portal: shortcuts in the Files app (left column) and in the folder pickers: each project
# folder the person belongs to, and /scratch. Runs when the person's portal process starts.
Rails.application.config.after_initialize do
  OodFilesApp.candidate_favorite_paths.tap do |paths|
    Dir.glob("/projects/*").sort.each do |dir|
      next unless File.directory?(dir) && File.readable?(dir) && File.executable?(dir)
      paths << FavoritePath.new(dir, title: "Project #{File.basename(dir)}")
    end
    paths << FavoritePath.new("/scratch", title: "Scratch (temporary)") if File.directory?("/scratch")
  end
rescue => e
  Rails.logger.error("Cannot add the folder shortcuts: #{e.message}")
end

# Programs the ICT team adds on demand (./manage.sh software add qgis) get their own tile: the app folder links into
# /software/.rp-portal, and the list of apps (normally cached for 6 hours) is read again when that folder changes.
Rails.application.config.to_prepare do
  next if SysRouter.respond_to?(:rp_cached_apps)
  SysRouter.singleton_class.class_eval do
    alias_method :rp_cached_apps, :apps
    define_method(:apps) do
      stamp = (File.mtime("/software/.rp-portal").to_i rescue 0)
      if stamp != @rp_stamp
        Rails.cache.delete("sys_apps")
        @rp_stamp = stamp
      end
      rp_cached_apps
    end
  end
rescue => e
  Rails.logger.error("Cannot watch for new programs: #{e.message}")
end
