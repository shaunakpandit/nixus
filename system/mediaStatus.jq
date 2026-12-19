# Normalises what system/mediaStatus.nix fetched into one list of open requests for glance.
# Input: {now, seerr, lidarr: {queue, wanted}, shelfmark: {status, requests}, podcasts, errors}; a source that
# couldn't be fetched is null and named in errors. checks.media-status-normalise runs this on fixtures.

def progress($size; $left): if ($size // 0) > 0 then 1 - ($left / $size) else null end;
def item($kind; $title; $state; $source): {
  kind: $kind, title: $title, state: $state, source: $source, progress: null, eta: null, detail: null
};
def book_kind: if (. // "") | test("audiobook") then "audiobook" else "ebook" end;

# Seerr's request status: 1 pending approval, 2 approved, 3 declined, 4 failed, 5 completed.
# Its media status 5 is available. downloadStatus is filled from the Sonarr/Radarr queues.
def seerr:
  .[]
  | select((.status | IN(1, 2, 4)) and .media.status != 5)
  | (.media.downloadStatus // []) as $downloads
  | item(
      (if .type == "tv" then "tv" else "movie" end);
      .title;
      (if .status == 1 then "pending"
       elif .status == 4 then "failed"
       elif ($downloads | length) > 0 then "downloading"
       else "searching" end);
      "seerr")
    + {
      progress: progress($downloads | map(.size) | add; $downloads | map(.sizeLeft) | add),
      eta: ($downloads | map(.estimatedCompletionTime // empty) | max),
      detail: ((.seasons // []) | map(.seasonNumber) | if length > 0 then "Season " + (map(tostring) | join(", ")) else null end)
    };

# trackedDownloadState: downloading, importPending, importing, importBlocked, imported, failedPending, failed.
def lidarr:
  .queue[]
  | (.trackedDownloadState // "") as $tracked
  | item(
      "music";
      ([.artist.artistName, .album.title // .title] | map(select(.)) | join(" — "));
      (if $tracked == "importBlocked" or .status == "failed" or .trackedDownloadStatus == "error"
          or ($tracked | startswith("failed")) then "failed"
       elif $tracked | startswith("import") then "importing"
       elif .status == "downloading" then "downloading"
       else "queued" end);
      "lidarr")
    + {
      progress: progress(.size; .sizeleft),
      eta: .estimatedCompletionTime,
      detail: (first(.statusMessages[]?.messages[]?) // .errorMessage)
    };

# Live tasks come from /api/status buckets; requests without a live task fill in the rest (pending approval,
# or a fulfilled request whose download failed and waits for its retry).
def shelfmark:
  ([.status // {} | to_entries[] | select(.key | IN("complete", "cancelled") | not) | .value[]]) as $tasks
  | ([$tasks[].request_id | select(.)]) as $live
  | ($tasks[]
      | item(
          (.content_type | book_kind);
          ([.title, .author] | map(select(.)) | join(" — "));
          ({queued: "queued", resolving: "searching", locating: "searching", downloading: "downloading", error: "failed"}[.status]
            // "queued");
          "shelfmark")
        + {
          progress: (if .status == "downloading" then (.progress // 0) / 100 else null end),
          detail: .status_message
        }),
    (.requests[]
      | select(.id as $id | $live | index($id) | not)
      | select(.status == "pending" or (.status == "fulfilled" and (.delivery_state | IN("complete", "none", "cancelled", null) | not)))
      | item(
          (.content_type | book_kind);
          ([.book_data.title, .book_data.author] | map(select(.)) | join(" — "));
          (if .status == "pending" then "pending"
           else {queued: "queued", downloading: "downloading", error: "failed"}[.delivery_state] // "searching" end);
          "shelfmark")
        + {detail: .last_failure_reason});

def podcasts:
  .[]
  | ((.currentDownload // empty | [., "downloading"]), (.queue[]? | [., "queued"]))
  | .[0] as $download
  | item("podcast"; ([$download.podcastTitle, $download.episodeDisplayTitle] | map(select(.)) | join(" — ")); .[1]; "audiobookshelf");

def order: {downloading: 0, importing: 1, queued: 2, searching: 3, pending: 4, failed: 5}[.state];

# eta goes out as seconds from now: glance formats times only in UTC.
def seconds_until($now): if . then [(sub("\\.[0-9]+"; "") | fromdateiso8601) - $now, 0] | max else null end;

.now as $now
| {
  updated: $now,
  requests: [
    (.seerr // [] | seerr),
    (.lidarr // {queue: []} | lidarr),
    (.shelfmark // {requests: []} | shelfmark),
    (.podcasts // [] | podcasts)
  ] | map(.eta |= seconds_until($now)) | sort_by(order, .kind, .title),
  wanted: {music: .lidarr.wanted},
  errors: (.errors // [])
}
