# Put the mise shims ahead of system tools such as Ubuntu's TexLab.
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) PATH="$HOME/.local/bin:$PATH" ;;
esac
mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
case ":$PATH:" in
    *":$mise_shims:"*) ;;
    *) PATH="$mise_shims:$PATH" ;;
esac
export PATH
unset mise_shims
