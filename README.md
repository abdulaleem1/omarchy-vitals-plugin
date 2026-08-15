# Omarchy Vitals

An Omarchy Quickshell bar widget that reports live CPU, memory, root storage,
temperature, network throughput, disk I/O, and GPU activity. Clicking the
widget opens a theme-aware dashboard with detailed system information.

## Install

Once this repository has a public remote, install it with:

```sh
omarchy plugin add https://github.com/<owner>/omarchy-vitals.git
omarchy plugin enable Abdul.vitals
```

The widget defaults to the right side of the bar and can be moved with the
normal Omarchy bar controls.

For local development, copy this directory to
`~/.config/omarchy/plugins/Abdul.vitals/`, then run
`omarchy-shell shell rescanPlugins`.
