# Work shell aliases. Ones naming company hosts (ssh, RDS endpoints) live in ~/.config/zsh/private.zsh
# on the machine instead, since this repo is public.
{
  programs.zsh = {
    shellAliases = {
      sb = "cd ~/Documents/sandbox/";
      # nixpkgs renames the binary so it doesn't clash with Boost.Build's b2
      b2 = "backblaze-b2";

      # Thea run scripts
      dep = "composer clear-cache && composer install && npm cache clean --force && npm ci";
      bld = "npm run build";
      dev = "npm run dev:all";
      tup = "bld && dev";
      ftup = "dep && bld && dev";
      logdb = "npm run worker";

      art = "php artisan migrate";
      pcc = "php artisan cache:clear";

      thea = "cd ~/GitHub/Thea";
      thea2 = "cd ~/GitHub/ClaudeThea/Thea";
      thea3 = "cd ~/GitHub/ClaudeThea/Thea2";
      devops = "cd ~/GitHub/DevOPs";
      pben = "thea && cd scripts/PromptBenchmarks/PromptBenchmarks";
      ben = ''cd "$HOME/EngineeringShareDrive/OneDrive - gradeify.io/EngineeringShare/PromptBenchmarks"'';

      opcreds = "op run --no-masking --env-file .env -- zsh -i -l";
      monitor = "npm run build && node dist/alerting/alerter.js";

      # Laravel log
      plog = "tail -f storage/logs/laravel.log";
      rplog = "bat storage/logs/laravel.log";
      rmplog = "rm storage/logs/laravel.log";
    };

    initContent = ''
      # Pick a line of the Laravel log with fzf, then page the log from there.
      fplog() {
        local log_file=storage/logs/laravel.log
        if [[ ! -f $log_file ]]; then
          echo 'Laravel log file not found at the specified path.'
          return 1
        fi
        local selected_line=$(rg --no-heading --line-number . $log_file | fzf --preview 'bat --color=always --style=numbers --line-range :500 --file-name {}' --preview-window=up:70% --height=80%)
        if [[ -z $selected_line ]]; then
          echo 'No line selected.'
          return
        fi
        local line_number=''${selected_line%%:*}
        if [[ $line_number =~ ^[0-9]+$ ]]; then
          bat --style=numbers --color=always --line-range $line_number: $log_file
        else
          echo 'Error: Unable to extract a valid line number.'
        fi
      }

      [[ -r ~/.config/zsh/private.zsh ]] && source ~/.config/zsh/private.zsh
    '';
  };
}
