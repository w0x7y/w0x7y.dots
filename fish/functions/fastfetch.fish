# The image logo needs ghostty's graphics; inside tmux / nvim use the text-only config
function fastfetch --wraps fastfetch
    if contains -- -c $argv; or contains -- --config $argv
        command fastfetch $argv
        return
    end
    set -l cfg ~/.config/fastfetch/config.jsonc
    if set -q TMUX; or set -q NVIM
        set cfg ~/.config/fastfetch/text.jsonc
    end
    command fastfetch -c $cfg $argv
end
