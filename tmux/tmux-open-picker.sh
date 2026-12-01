#!/bin/bash

set -euo pipefail

script_dir="$(cd "$(dirname "$0")" && pwd)"

# Extract URLs and local paths while treating common delimiters as
# boundaries. Keep balanced parentheses because they are valid in URLs, but
# remove an unmatched closing parenthesis commonly added by prose.
extract_links() {
    perl -0777 -ne '
        my @links;

        while (m{https?://[^\s<>"\x27{}\[\]]+}g) {
            my $url = $&;
            while ($url =~ /[.,;:!?]$/ ||
                   ($url =~ /\)$/ &&
                    ($url =~ tr/(//) < ($url =~ tr/)//))) {
                chop $url;
            }
            push @links, [$-[0], $url]
                if $url =~ m{^https?://[A-Za-z0-9][A-Za-z0-9._-]*(?::[0-9]+)?(?:[/?#][^\s<>"\x27{}\[\]]*)?$};
        }

        # A path may contain spaces, so do not use whitespace or file
        # extensions as its terminator. The filesystem filter below trims
        # prose and confirms that the candidate is an existing file or folder.
        my $path_capture = $_;
        $path_capture =~ s/[ \t]*\r?\n[ \t]*/\n/g;

        # Join a hard-wrapped path only when the previous line ends with a
        # directory slash and the next line is not another path.
        # This preserves adjacent paths while handling output such as:
        #   /tmp/RenderPreview/
        #   Preview Snapshot.png
        my $path_text = $path_capture;
        my $path_prefix = qr{(?:(?:file://)?/|\.\.?/|(?:[A-Za-z0-9._-]+/)+)};
        my $bare_filename = qr{(?:[A-Za-z0-9][A-Za-z0-9_.-]*\.[A-Za-z0-9][A-Za-z0-9_.-]*|Makefile|makefile|GNUmakefile|Dockerfile|Containerfile|Gemfile|Rakefile|Procfile|Brewfile|Justfile|Taskfile|LICENSE|README|CHANGELOG|NOTICE|\.gitignore|\.dockerignore|\.editorconfig)};
        $path_text =~ s{($path_prefix[^\r\n]*?/)[ \t]*\r?\n[ \t]*(?!(?:/|\.\.?/|file://|[A-Za-z0-9._-]+/))}{$1}g;

        my $path_offset = 0;
        for my $path_line (split /\r?\n/, $path_text, -1) {
            while ($path_line =~ m{(?<![\w:./-])($path_prefix[^<>"\x27{}\[\]]*?)(?=$|[<>"\x27{}\[\],;:!?\)]|\xE2\x80\xBA|\xE2\x94\x80|\xE2\x80\xA2|[ \t]+(?=$path_prefix))}g) {
                push @links, [$path_offset + $-[0], $1];
            }
            while ($path_line =~ m{(?<![\w:./:-])($bare_filename)(?![\w./-])}g) {
                push @links, [$path_offset + $-[0], $1];
            }
            $path_offset += length($path_line) + 1;
        }

        my $directory_offset = 0;
        for my $directory_line (split /\r?\n/, $_) {
            while ($directory_line =~ m{(?<![\w:./-])($path_prefix[^<>"\x27{}\[\]]*?/)(?=$|[<>"\x27{}\[\],;:!?\)]|\xE2\x80\xBA|\xE2\x94\x80|\xE2\x80\xA2|[ \t]+(?=$path_prefix))}g) {
                push @links, [$directory_offset + $-[0], $1];
            }
            $directory_offset += length($directory_line) + 1;
        }

        for my $link (sort { $a->[0] <=> $b->[0] } @links) {
            print $link->[1], "\n";
        }
    '
}

local_path_for_link() {
    local link="$1"

    case "$link" in
        file:///*) printf '%s\n' "${link#file://}" ;;
        /*) printf '%s\n' "$link" ;;
        ./*|../*) printf '%s/%s\n' "${base_directory%/}" "$link" ;;
        *) printf '%s/%s\n' "${base_directory%/}" "$link" ;;
    esac
}

canonical_path() {
    local path="$1"
    local directory filename canonical

    if [ -d "$path" ]; then
        canonical=$(cd -P "$path" && pwd -P)
        while [ "${canonical#//}" != "$canonical" ]; do
            canonical="${canonical#/}"
        done
        printf '%s\n' "$canonical"
        return
    fi

    directory=$(dirname "$path")
    filename=$(basename "$path")
    canonical=$(cd -P "$directory" && pwd -P)
    while [ "${canonical#//}" != "$canonical" ]; do
        canonical="${canonical#/}"
    done
    printf '%s/%s\n' "$canonical" "$filename"
}

find_existing_path() {
    local path="$1"

    while [ -n "$path" ]; do
        if [ -f "$path" ] || [ -d "$path" ]; then
            canonical_path "$path"
            return
        fi

        case "$path" in
            *.) path="${path%.}" ;;
            *" "*) path="${path% *}" ;;
            *) return 1 ;;
        esac
    done

    return 1
}

filter_openable_links() {
    local -a candidates=()
    local link local_path resolved_path

    while IFS= read -r link; do
        candidates+=("$link")
    done

    for link in "${candidates[@]}"; do
        case "$link" in
            http://*|https://*)
                printf '%s\n' "$link"
                ;;
            *)
                if local_path=$(local_path_for_link "$link") &&
                   resolved_path=$(find_existing_path "$local_path"); then
                    printf '%s\n' "$resolved_path"
                fi
                ;;
        esac
    done
}

reverse_unique() {
    awk '!seen[$0]++ { items[++count] = $0 }
         END { for (i = count; i > 0; i--) print items[i] }'
}

unique_lines() {
    awk '!seen[$0]++'
}

link_kind() {
    local link="$1"
    local path extension

    case "$link" in
        http://*|https://*)
            printf '%s\n' 'URL'
            return
            ;;
        file:///*)
            path="${link#file://}"
            ;;
        /*)
            path="$link"
            ;;
        *)
            printf '%s\n' 'File'
            return
            ;;
    esac

    if [ -d "$path" ]; then
        printf '%s\n' 'Finder'
        return
    fi

    extension="${path##*.}"
    extension=$(printf '%s' "$extension" | tr '[:upper:]' '[:lower:]')
    case "$extension" in
        avif|bmp|gif|heic|heif|jpeg|jpg|png|svg|tif|tiff|webp)
            printf '%s\n' 'Image'
            ;;
        3g2|3gp|avi|flv|m2ts|m4v|mkv|mov|mp4|mpeg|mpg|mts|ogv|ts|webm|wmv)
            printf '%s\n' 'Movie'
            ;;
        *)
            printf '%s\n' 'File'
            ;;
    esac
}

format_picker_entries() {
    local kind name display_path

    while IFS= read -r link; do
        kind=$(link_kind "$link")
        case "$link" in
            file:///*)
                display_path="${link#file://}"
                ;;
            /*)
                display_path="$link"
                ;;
            *)
                display_path=""
                ;;
        esac

        if [ "$display_path" = "/" ]; then
            name=""
        elif [ -n "$display_path" ]; then
            name=$(basename "$display_path")
        else
            name="$link"
        fi
        printf '%-8s %-36s %s\t%s\n' "${kind}:" "$name" "$display_path" "$link"
    done
}

target=""
picker=false
debug=false
debug_pane=false

while [ "$#" -gt 0 ]; do
    case "$1" in
        --picker) picker=true ;;
        --picker-popup) ;;
        --debug) debug=true ;;
        --debug-pane) debug_pane=true ;;
        --target)
            shift
            target="${1:?missing pane target}"
            ;;
        *)
            printf 'Unknown option: %s\n' "$1" >&2
            exit 2
            ;;
    esac
    shift
done

history_lines="${TMUX_OPEN_HISTORY_LINES:-300}"
case "$history_lines" in
    ''|0|*[!0-9]*)
        printf 'TMUX_OPEN_HISTORY_LINES must be a positive integer\n' >&2
        exit 2
        ;;
esac

if [ "$picker" = true ]; then
    source_pane=$(tmux display-message -p '#{pane_id}')
    tmux display-popup -B -E -w 80% -h 80% "$0" --target "$source_pane" --picker-popup
    exit 0
fi

if [ "$debug" = true ]; then
    source_pane=$(tmux display-message -p '#{pane_id}')
    tmux split-window -v -l 24 "$0" --target "$source_pane" --debug-pane
    exit 0
fi

pane_current_path() {
    if [ -n "$target" ]; then
        tmux display-message -p -t "$target" '#{pane_current_path}'
    else
        tmux display-message -p '#{pane_current_path}'
    fi
}

base_directory=$(pane_current_path)

capture_pane() {
    local mode="$1"
    local -a capture_options

    capture_options=(-p -S "-$history_lines")
    if [ "$mode" = joined ]; then
        capture_options=(-J "${capture_options[@]}")
    fi
    if [ -n "$target" ]; then
        capture_options+=(-t "$target")
    fi

    tmux capture-pane "${capture_options[@]}"
}

if [ "$debug_pane" = true ]; then
    raw_capture=$(capture_pane raw)
    joined_capture=$(capture_pane joined)

    printf '%s\n' '=== RAW CAPTURE (wraps/newlines preserved) ==='
    printf '%s\n' "$raw_capture" | rg -n -C 2 'ActionArtifacts|RenderPreview|Preview Snapshot' || printf '%s\n' '(no matching path text)'

    printf '%s\n' '=== JOINED CAPTURE (-J) ==='
    printf '%s\n' "$joined_capture" | rg -n -C 2 'ActionArtifacts|RenderPreview|Preview Snapshot' || printf '%s\n' '(no matching path text)'

    printf '%s\n' '=== EXTRACTED CANDIDATES (before filesystem filter) ==='
    extracted_candidates=$(printf '%s\n' "$joined_capture" | extract_links | unique_lines)
    if [ -n "$extracted_candidates" ]; then
        while IFS= read -r candidate; do
            visible_candidate=$(printf '%s' "$candidate" | sed 's/ /·/g; s/\t/→/g')
            printf '[%s]\n' "$candidate"
            printf '[visible: %s]\n' "$visible_candidate"
            case "$candidate" in
                http://*|https://*)
                    printf '[exists: n/a]\n'
                    ;;
                *)
                    if candidate_path=$(local_path_for_link "$candidate") &&
                       find_existing_path "$candidate_path" >/dev/null; then
                        printf '[exists: yes]\n'
                    else
                        printf '[exists: no]\n'
                    fi
                    ;;
            esac
        done <<< "$extracted_candidates"
    else
        printf '%s\n' '(none)'
    fi

    printf '%s\n' '=== EXTRACTED OPENABLE CANDIDATES ==='
    candidates=$(printf '%s\n' "$extracted_candidates" | filter_openable_links | reverse_unique)
    if [ -n "$candidates" ]; then
        while IFS= read -r candidate; do
            visible_candidate=$(printf '%s' "$candidate" | sed 's/ /·/g; s/\t/→/g')
            printf '[%s]\n' "$candidate"
            printf '[visible: %s]\n' "$visible_candidate"
        done <<< "$candidates"
    else
        printf '%s\n' '(none)'
    fi

    printf '\n%s\n' 'Press Enter to close this debug pane.'
    read -r _ || true
    exit 0
fi

if [ "$picker" = false ]; then
    joined_capture=$(capture_pane joined)
    links=$(printf '%s\n' "$joined_capture" | extract_links | unique_lines | filter_openable_links | reverse_unique)
fi

if [ -z "$links" ]; then
    tmux display-message "No openable URLs, files, or folders found"
    exit 0
fi

selection=$(printf '%s\n' "$links" | format_picker_entries | "$script_dir/tmux-fzf.sh" \
    --prompt="Open> " \
    --reverse \
    --height=100% \
    --margin=1 \
    --border=rounded \
    --no-multi \
    --delimiter=$'\t' \
    --with-nth=1 \
    --nth=1 \
    --bind='ctrl-k:kill-line' || true)
case "$selection" in
    *$'\t'*) link="${selection#*$'\t'}" ;;
    URL:\ *) link="${selection#URL: }" ;;
    *) link="$selection" ;;
esac

if [ -n "$link" ]; then
    if "$script_dir/tmux-desktop.sh" open "$link"; then
        tmux display-message "Opened: $link"
    else
        tmux display-message "Could not open: $link"
    fi
fi
