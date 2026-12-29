use std/config light-theme

$env.CARAPACE_LENIENT = 1 # https://carapace-sh.github.io/carapace-bin/setup/environment.html#carapace_lenient

let carapace_completer = {|place|
    # When completing a wrapped command, ask carapace about the underlying command.
    let command = if $place.command.0 == "with-aws" {
        $place.command | skip 1
    } else {
        $place.command
    }
    if ($command | is-empty) {
        []
    } else {
        carapace $command.0 nushell ...$command | from json
    }
}

$env.config = {
 color_config: (light-theme)
 show_banner: false,
 buffer_editor : $env.EDITOR
 completions: {
   case_sensitive: false # case-sensitive completions
   quick: true    # set to false to prevent auto-selecting completions
   partial: true    # set to false to prevent partial filling of the prompt
   algorithm: "fuzzy"
   external: {
   # set to false to prevent nushell looking into $env.PATH to find more suggestions
   enable: true
   # set to lower can improve completion performance at the cost of omitting some options
    max_results: 100
    completer: $carapace_completer # check 'carapace_completer'
  }
 }
}

def to_print0 [] {
    $in | str join (char -i 0)
}

def from_print0 [] {
     $in | bytes split (char -i 0) | each { decode }
}

def __parse_cmd [] {
  let text = $in
}


$env.config.keybindings ++= [
  {
    name: fuzzy_path_completion
    modifier: control
    keycode: char_t
    mode: [emacs, vi_normal, vi_insert]
    event: {
      send: executehostcommand
      cmd: "
        let path = (rg --files | lines | input list --fuzzy 'Select path:')
        if $path != null {
          commandline edit --insert $path
        }
      "
    }
  }
]

  # Usage: with-aws terraform plan
  # Nushell commands and pipelines can be passed as a closure:
  # with-aws { aws s3 ls | lines }
  def --wrapped with-aws [command: any, ...args: string] {
     let creds = (aws configure export-credentials --format process | from json)

     with-env {
       AWS_ACCESS_KEY_ID: $creds.AccessKeyId
       AWS_SECRET_ACCESS_KEY: $creds.SecretAccessKey
       AWS_SESSION_TOKEN: $creds.SessionToken
     } {
       if (($command | describe) == "closure") {
         do $command
       } else {
         run-external $command ...$args
       }
     }
   }


# def --env awsenv [] {
#    export-env {
#       let credentials_file = (open ~/.aws/credentials | from ini)
#       let profile = ($credentials_file | columns | input list --fuzzy)
#       let credentials = ($credentials_file | get $profile)
#
#       $env.AWS_PROFILE = $profile
#       $env.AWS_ACCESS_KEY_ID = $credentials.aws_access_key_id
#       $env.AWS_SECRET_ACCESS_KEY = $credentials.aws_secret_access_key
#
#    }
# }

def tf [] {
  terraform plan -json | from json -o | where type == planned_change | get change.resource.addr | input list -m | each {|target| $"-target=($target)"} | str join " " |  commandline edit --replace $"terraform apply ($in)"
}

 def fetch-nix-index [] {
       let arch = if $nu.os-info.arch == "arm64" {
           "aarch64"
       } else {
           $nu.os-info.arch
       }

       let os_name = $nu.os-info.name | str lowercase
       let os = if $os_name == "macos" {
           "darwin"
       } else {
           $os_name
       }

       let filename = $"index-($arch)-($os)"
       let cache_dir = ($nu.home-dir | path join ".cache" "nix-index")
       let files_path = ($cache_dir | path join "files")
       let url = $"https://github.com/nix-community/nix-index-database/releases/latest/download/($filename)"

       mkdir $cache_dir
       http get --raw $url | save --force $files_path
}


def ruff-nvim [] {
  ruff check --output-format=concise | nvim +copen -q -
}

def awsl [] {
  with-aws { awslogs get -G -S -w (with-aws awslogs groups | lines | input list -f) }
}

def --env nix-gh [] {
       let token = (gh auth token | str trim)
       if ($token | is-empty) {
           error make { msg: "gh returned an empty token; run
 `gh auth login` first" }
       }
       $env.NIX_CONFIG = $"access-tokens = github.com=($token)"
}

# Sync Android app internal data (/data/data/<app_id>), /sdcard/Android/media/<app_id>, and 5s logcat.
# Usage:
#   adb-app-sync pull [src_serial] [work_dir]
#   adb-app-sync push [dst_serial] <app_id> [work_dir]
#   adb-app-sync push <app_id> [work_dir]
def adb-app-sync [
  action: string # "pull" or "push"
  arg1?: string  # pull: [src_serial] | push: [dst_serial] or <app_id>
  arg2?: string  # pull: [work_dir]   | push: <app_id> or [work_dir]
  arg3?: path    # push: [work_dir] when both <dst_serial> and <app_id> are given
] {
  let resolve_target = {|serial|
    if ($serial | is-not-empty) {
      ^adb -s $serial get-state | ignore
      { args: ["-s", $serial], label: $serial }
    } else {
      let devices = (
        ^adb devices
        | lines
        | skip 1
        | parse "{id}\t{state}"
        | where state == "device"
        | get id
      )
      match ($devices | length) {
        0 => { error make { msg: "No connected ADB devices found." } }
        1 => { { args: [], label: $"($devices.0) auto" } }
        _ => { error make { msg: $"Multiple ADB devices connected (($devices | str join ', ')). Pass a serial explicitly." } }
      }
    }
  }

  let capture_logcat = {|adb_args, out_file|
    do { ^timeout 5s adb ...$adb_args logcat | save --force $out_file } | complete | ignore
  }

  match $action {
    "pull" => {
      let base_dir = ($arg2 | default ($env.WORK_DIR? | default $env.PWD))
      let target = (do $resolve_target $arg1)

      let packages = (
        ^adb ...$target.args shell pm list packages -3
        | lines
        | each { str trim | str replace --regex '^package:' '' }
        | where { is-not-empty }
        | uniq
        | sort
      )
      if ($packages | is-empty) {
        error make { msg: $"No third-party packages found on ($target.label)." }
      }

      let app_id = ($packages | input list --fuzzy $"Select app \(($target.label)\)")
      if ($app_id | is-empty) {
        error make { msg: "No app selected; aborting." }
      }

      let app_dir = ($base_dir | path join $app_id)
      let media_dir = ($app_dir | path join "media")
      let archive = ($app_dir | path join "data.tar")
      mkdir $app_dir

      print $"Force-stopping ($app_id) on ($target.label)..."
      ^adb ...$target.args shell am force-stop $app_id

      print $"Pulling /data/data/($app_id) to ($archive)..."
      ^adb ...$target.args exec-out run-as $app_id tar -cf - $"--exclude=($app_id)/files/sockets" -C /data/data/ $app_id
      | save --raw --force $archive

      let remote_media = $"/sdcard/Android/media/($app_id)"
      let has_media = (do { ^adb ...$target.args shell $"[ -d '($remote_media)' ]" } | complete).exit_code == 0
      if $has_media {
        print $"Pulling ($remote_media) to ($media_dir)..."
        mkdir $media_dir
        ^adb ...$target.args pull -a $"($remote_media)/." $"($media_dir)/"
      } else {
        print $"No ($remote_media) directory found on ($target.label); skipping media pull."
      }

      let logcat_file = ($app_dir | path join "logcat.txt")
      print $"Capturing 5s of logcat to ($logcat_file)..."
      do $capture_logcat $target.args $logcat_file

      print $"Done. Saved to: ($app_dir)"
    }

    "push" => {
      if ($arg1 | is-empty) {
        error make { msg: "Usage: adb-app-sync push [dst_serial] <app_id> [work_dir]" }
      }

      let parsed = if ($arg2 | is-not-empty) and not ($arg2 | str starts-with "/") and not ($arg2 | str starts-with "./") {
        { dst_serial: $arg1, app_id: $arg2, work_dir: $arg3 }
      } else {
        { dst_serial: null, app_id: $arg1, work_dir: $arg2 }
      }

      let base_dir = ($parsed.work_dir | default ($env.WORK_DIR? | default $env.PWD))
      let app_dir = ($base_dir | path join $parsed.app_id)
      let archive = ($app_dir | path join "data.tar")
      let media_dir = ($app_dir | path join "media")

      if not ($archive | path exists) {
        error make { msg: $"Archive not found at '($archive)'" }
      }

      let target = (do $resolve_target $parsed.dst_serial)

      print $"Force-stopping ($parsed.app_id) on ($target.label)..."
      ^adb ...$target.args shell am force-stop $parsed.app_id

      print $"Restoring ($archive) into ($parsed.app_id) on ($target.label)..."
      open --raw $archive
      | ^adb ...$target.args exec-out run-as $parsed.app_id tar -xf - --no-same-owner -C /data/data/

      if ($media_dir | path exists) {
        let remote_media = $"/sdcard/Android/media/($parsed.app_id)"
        print $"Pushing ($media_dir) to ($remote_media)..."
        ^adb ...$target.args shell $"mkdir -p '($remote_media)'"
        ^adb ...$target.args push $"($media_dir)/." $"($remote_media)/"
      } else {
        print $"No local ($media_dir) folder; skipping media push."
      }

      let logcat_file = ($app_dir | path join "restore_logcat.txt")
      print $"Launching ($parsed.app_id) and capturing 5s of logcat to ($logcat_file)..."
      do {
        ^adb ...$target.args shell monkey -p $parsed.app_id -c android.intent.category.LAUNCHER 1
      } | complete | ignore
      do $capture_logcat $target.args $logcat_file

      print $"Done. Restored from: ($app_dir)"
    }

    _ => {
      error make { msg: $"Unknown action '($action)'. Expected 'pull' or 'push'." }
    }
  }
}
