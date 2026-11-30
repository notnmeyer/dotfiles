function prune-merged --description "delete local branches that are merged into the default branch"
    argparse h/help n/dry-run y/yes g/gone -- $argv
    or return 1

    if set -q _flag_help
        echo "usage: prune-merged [-n|--dry-run] [-y|--yes] [-g|--gone]"
        echo "  -n  show branches, do not delete them"
        echo "  -y  do not ask for confirmation"
        echo "  -g  also delete branches whose upstream is gone (squash merges)"
        return 0
    end

    if not git rev-parse --is-inside-work-tree >/dev/null 2>&1
        echo "error: not inside a git repository" >&2
        return 1
    end

    git fetch --prune --quiet 2>/dev/null

    set -l base (git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
    if test -z "$base"
        for candidate in origin/main origin/master main master
            if git rev-parse --verify --quiet $candidate >/dev/null
                set base $candidate
                break
            end
        end
    end
    if test -z "$base"
        echo "error: could not find the default branch" >&2
        return 1
    end
    set -l default_branch (string replace -r '^origin/' '' -- $base)

    set -l protected $default_branch main master develop
    set -l merged
    set -l gone

    for line in (git branch --merged $base --format='%(refname:short)|%(worktreepath)')
        set -l parts (string split '|' -- $line)
        if contains -- $parts[1] $protected; or test -n "$parts[2]"
            continue
        end
        set -a merged $parts[1]
    end

    if set -q _flag_gone
        for line in (git branch --format='%(refname:short)|%(worktreepath)|%(upstream:track)')
            set -l parts (string split '|' -- $line)
            if test "$parts[3]" != "[gone]"; or contains -- $parts[1] $protected $merged; or test -n "$parts[2]"
                continue
            end
            set -a gone $parts[1]
        end
    end

    if test (count $merged) -eq 0 -a (count $gone) -eq 0
        echo "no merged branches to delete (base: $base)"
        return 0
    end

    echo "base: $base"
    for b in $merged
        echo "  merged: $b"
    end
    for b in $gone
        echo "  gone:   $b"
    end

    if set -q _flag_dry_run
        return 0
    end

    if not set -q _flag_yes
        read -l -P "delete these branches? [y/N] " answer
        if not string match -qi 'y*' -- $answer
            echo "aborted"
            return 1
        end
    end

    git branch -D $merged $gone
end
