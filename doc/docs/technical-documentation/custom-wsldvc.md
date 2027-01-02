# Staging a custom Windows WSLg DVC plugin

The custom system VHD and Windows DVC plugin are different artifacts. To test
a rebuilt plugin, configure WSL with the same existing custom kernel/VHD
options plus `-DWSL_CUSTOM_WSLDVC_DIR=C:/path/to/plugin`. The directory must
contain WSLDVCPlugin.dll and its matching PDB from the same x64 (or ARM64)
build. This does not substitute MSRDC, DXCore, or other Microsoft binaries.

The installer uses PACKAGE_INPUT_DIR/WSLDVCPlugin.dll; local builds link the
selected file into bin. Signed pipeline builds must stage the corresponding
signed plugin into PACKAGE_INPUT_DIR, not reuse a stock signed DLL. Do not
change Windows global RDP security settings. The optional plugin remains
subject to Windows code-signing policy.

Run scripts/check-windows-graphics-boundary.ps1 on the Windows host after
installing and launching WSLg. This read-only report records the actual
client arguments, file identities, plugin registration, RDP settings,
display adapter drivers, and recent RDP client events. Review logs before
sharing; they may contain connection identifiers or local paths.
