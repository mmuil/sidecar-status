# sidecar-status

A macOS menu bar app that shows whether Sidecar (Mac → iPad as a display) is connected, and whether it runs over a **USB cable** or **wirelessly**.

| Icon | State |
| --- | --- |
| iPad, dimmed | Sidecar not connected |
| iPad + cable | Connected over USB |
| iPad + Wi-Fi | Connected wirelessly |
| iPad + ? | Connected, link could not be identified |

The menu shows the state and the network interface (e.g. `Sidecar: wired, USB (anri1)`), and has **Open Displays Settings…** and **Launch at Login**.

## How it works

macOS has no public API for this, but Sidecar always runs over a network connection to the iPad, including when the cable is used:

- `SidecarDisplayAgent` holds a TCP connection to the iPad only while a session is up. That, or a screen named "Sidecar Display", means Sidecar is active.
- The connection goes to the iPad's link-local IPv6 address. The kernel embeds the interface index in that address, which identifies the link:
  - `anpi*` or `anri*`: **wired** (USB cable). `anpi0`–`anpi2` are the Mac's own USB-C ports, used when the iPad is plugged straight into one; `anri*` appears when the iPad is reached through the USB device stack.
  - `awdl0` (Apple Wireless Direct Link) or a Wi-Fi interface: **wireless**.

The app reads the sockets with `libproc` (`proc_pidinfo` / `proc_pidfdinfo`); it needs no special permissions, and it polls every 2 seconds and refreshes immediately when displays change. The equivalent shell check:

```bash
lsof -nP -a -c SidecarRelay -iTCP -sTCP:ESTABLISHED   # peer fe80:<scope>::… → ifconfig | grep "scopeid 0x<scope>"
```

## Build and install

Requires macOS 14+ and Xcode (or the Swift toolchain).

```bash
scripts/build-app.sh             # builds build/sidecar-status.app
scripts/build-app.sh --install   # also copies it to /Applications and starts it
```

The app is ad-hoc signed for local use. Turn on **Launch at Login** from its menu once it is in `/Applications`.

Print the state from the command line (exit code 0 when connected, 1 when not):

```bash
/Applications/sidecar-status.app/Contents/MacOS/sidecar-status --print
```

## Develop

CI (GitHub Actions, `.github/workflows/ci.yml`) builds, runs the tests and builds the app bundle on every pull request and push to `main`; the zipped `.app` is kept as a workflow artifact.

```bash
swift build
swift test
swift run sidecar-status --print
```

- `Sources/SidecarCore`: detection (`SidecarProbe`) and the pure decision logic (`LinkClassifier`), which is unit-tested.
- `Sources/SidecarStatus`: the menu bar app.
