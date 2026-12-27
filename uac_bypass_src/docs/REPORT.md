# IeAxiInstaller2 lab report

## Result

The full native chain produced a prompt-free Medium-to-High transition from an interactive split-token local administrator on the tested Windows 11 VM. The fixed token probe reported:

```text
ElevationType=2
SessionId=1
IntegrityRid=12288
AdministratorsAttributes=0x0000000F
```

The optional High-to-SYSTEM stage also completed and opened a visible SYSTEM
console in the active desktop session. It uses an existing administrator token
privilege and does not create a service or scheduled task.

## Tested environment

- Windows 11, build `26100.9168`
- x86-64 binaries built with MinGW-w64
- Interactive Medium-integrity split-token local administrator
- UAC enabled

These results apply to that environment. Windows servicing can change COM behavior, broker policy, cache handling, or interface availability.

## Elevation chain

The helper performs the following fixed sequence:

1. Masquerade the process parameters and loader identity required by the broker path.
2. Activate CLSID `{BDB57FF2-79B9-4205-9447-F5FE85F37312}`.
3. Call `InitializeAdminInstaller` and query `IID_IEAxiInstaller2` `{BC0EC710-A3ED-4F99-B14F-5FD59FDACEA3}`.
4. Call `VerifyFile` for the trusted `consent.exe` source and obtain its cache destination.
5. Use elevated `IFileOperation` to remove the protected cached item and move a same-named staging payload into place.
6. Verify the copied bytes and call `RunSetupCommand`.

On the tested build, `RunSetupCommand` returned `0x80070057` after the fixed payload launched. That HRESULT is retained in the debug evidence and is not treated as proof by itself; the payload token report is the proof.

## Modes

- `--poc`: fixed High-integrity token report.
- `--shell`: fixed High-integrity `cmd.exe`.
- `--ps`: fixed High-integrity Windows PowerShell.
- `--system-poc`: fixed SYSTEM token report.
- `--system-shell`: fixed SYSTEM `cmd.exe`.
- `--system-ps`: fixed SYSTEM Windows PowerShell.

The wrapper validates its mode and optional title, resolves only fixed sibling filenames, removes stale evidence before each run, and reports missing output as failure. `--verbose` prints `%TEMP%\elevate_debug.txt` in execution order.

## Known limits

- This is a lab PoC, not a general exploit framework.
- It has been validated only on the build listed above.
- A UAC consent dialog is a failed result.
- The Medium-to-High stage applies to a split-token administrator. It does not turn an unrelated standard-user account into an administrator.
- The SYSTEM modes require the High stage and a suitable accessible SYSTEM token in the active environment.
