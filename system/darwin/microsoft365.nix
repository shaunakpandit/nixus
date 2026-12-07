# Teams, and OneDrive, which syncs SharePoint libraries into Finder (Sync on a SharePoint library
# in the browser). Microsoft AutoUpdate keeps both current.
{
  homebrew.casks = [
    "microsoft-teams"
    # The .pkg refuses to install over an App Store copy of OneDrive; remove that first.
    "onedrive"
  ];
}
