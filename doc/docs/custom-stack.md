# Custom Linux stack packaging

The default build still consumes Microsoft's NuGet packages. To test a newer Windows MSRDC independently, build without custom options. To package the Android-enabled kernel and WSLg image, stage artifacts from the corresponding architecture and record their source commits.

| WSL target | Kernel/WSLg architecture |
| --- | --- |
| x64 | x86_64 |
| arm64 | aarch64 |

Stage the kernel binary as `kernel` and its matching modules VHD as `artifacts.vhd` in one directory. Stage the WSLg system VHD separately. Do not mix architectures or kernel/module builds.

Example from the repository root (after installing the prerequisites in dev-loop.md):

```powershell
cmake . -A x64 -DCMAKE_BUILD_TYPE=Release -DWSL_CUSTOM_KERNEL_DIR=C:/stage/x64/kernel -DWSL_CUSTOM_KERNEL_VERSION=7.3.11-custom -DWSL_CUSTOM_SYSTEM_VHD=C:/stage/x64/system.vhd -DWSL_CUSTOM_WSLG_VERSION=dev-custom
cmake --build . --config Release -- -m
```

Use the actual artifact versions in place of the examples. Both overrides are independent. The MSI and development binary staging use the selected artifacts, while the Windows RDP plugin, RDP configuration and MSRDC remain from the upstream NuGet dependencies. This is intentional until custom host-side plugin compatibility is validated.

For ARM64 use a fresh checkout/build tree, `-A arm64`, and matching ARM64 artifacts. The configure step checks file presence, not binary architecture or kernel/module compatibility; verify these before staging.

## Validation

- Build stock and custom packages separately; verify the reported component versions.
- Inspect MSI payload and compare SHA-256 hashes against staged artifacts.
- Test stock WSLg with custom kernel, then custom WSLg with the same host and kernel.
- Verify X11, Wayland, RDP, GPU rendering, then Waydroid.
- Retain the stock installer and back up distributions/configuration before deployment.
- Clear existing .wslconfig component overrides when testing the bundled payload.

Automated cross-repository artifact acquisition, provenance verification and Windows CI are follow-up work.
