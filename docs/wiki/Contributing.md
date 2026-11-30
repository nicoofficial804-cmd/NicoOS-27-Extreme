# Contributing

Everyone is welcome to ask questions, report defects and improve the documentation.

## Ask a question

Open GitHub Discussions and use the **Q&A** category:
https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/discussions

Include:

- ISO version (ISO1 Stable) and SHA-256
- hardware or VM configuration (CPU, GPU, RAM, firmware mode)
- exact steps to reproduce
- relevant logs (`journalctl -b -u sddm`, `hyprctl version`)

## Report a bug

Open an issue: https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/issues

A good report states what you expected, what happened, and how to reproduce it. One
problem per issue is easier to track.

## Improve the documentation

This wiki source lives in [`docs/wiki/`](https://github.com/nicoofficial804-cmd/NicoOS-27-Extreme/tree/main/docs/wiki).
Edit a page and open a pull request, or open an issue with the proposed text if you
prefer not to use git.

Please keep changes focused, factual and in the language of the page. Do not claim
something works unless you actually checked it; separate what you verified from what
you did not.

## Code contributions

- Follow the existing conventions of the component you touch.
- Keep the Hyprland/Wayland architecture and the NicoOS branding.
- Octopi remains the only graphical pacman interface; Discover stays Flatpak-only.
- Describe how you checked the change (build or manual review).
