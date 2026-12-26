# The Two-Body Problem

**Date:** December 2026  
**Status:** Temporarily stabilised — under investigation  
**System:** Fedora 44, KDE Plasma, Wayland, Caelestia

## 1. System configuration

Orfeas is an HP Victus laptop with a hybrid graphics
configuration.

| Component | Specification |
|---|---|
| CPU | Intel Core i5-12450H |
| Integrated GPU | Intel Alder Lake UHD Graphics |
| Dedicated GPU | NVIDIA GA107, 4 GB VRAM |
| RAM | 16 GB |
| Intel graphics driver | i915 |
| NVIDIA graphics driver | Nouveau |
| Display server | Wayland |
| Compositor | KWin |
| Shell | Caelestia / Quickshell |

The system contains two GPUs with different responsibilities.

The integrated GPU is suitable for everyday desktop use
and applications that do not require significant graphics
processing power.

The dedicated NVIDIA GPU provides additional computational
and graphical capabilities but consumes more power.

Ideally, both should coexist, allowing the system to use
the appropriate GPU depending on the workload.

## 2. Background

Before this incident, Orfeas had already exhibited several
potentially graphics-related problems:

- Unreliable suspend and resume.
- Graphics-related errors.
- Occasional desktop instability.
- Unreasonably long shutdown times.
- Incomplete NVIDIA GPU monitoring in Caelestia.

Whether these problems share a common cause remains
under investigation.

## 3. The incident — December 26, 2026

While attempting to boot Fedora using kernel
7.3.8-200.fc44.x86_64, the system became unresponsive.

The following error appeared repeatedly:

    nouveau 0000:01:00.0: timer: stalled at ffffffffffffffff

After several minutes, the system displayed a kernel
stack trace containing numerous Nouveau functions,
including functions related to GPU memory management.

The computer subsequently powered off.

At this point, the priority was to recover access to
the operating system without modifying or reinstalling it.

## 4. Initial recovery

Fedora retains previous kernel versions, which can be
selected from the GRUB boot menu.

I selected the previous kernel:

    7.3.6-200.fc44.x86_64

The system booted successfully.

I verified the running kernel with:

    uname -r

This allowed me to access the desktop and retrieve
the logs from the failed boot.

## 5. Collecting diagnostic evidence

I exported the kernel messages from the previous boot:

    sudo journalctl -k -b -1 --no-pager > ~/nouveau-crash.txt

I also collected the final 200 journal entries:

    sudo journalctl -b -1 -n 200 --no-pager \
        > ~/shutdown-diagnostics.txt

The first command collects kernel-level messages,
whereas the second includes messages from system services
and other components.

Together, these logs allow investigation of both the
graphics failure and the behaviour of the system during
shutdown.

## 6. Findings from the failed boot

The kernel logs contained several recurring Nouveau errors.

### 6.1 GPU firmware communication failure

    Failed to query GCX readiness (returned -110)

Error -110 corresponds to a timeout.

Nouveau attempted to obtain a response from the GPU
firmware but did not receive one within the expected time.

The accompanying stack trace included:

    nouveau_pmops_runtime_suspend
    pci_pm_runtime_suspend
    pm_runtime_work

These functions are associated with runtime power
management.

This provides evidence that the first observed failure
occurred while the system was managing the power state
of the NVIDIA GPU.

### 6.2 GPU timer stalls

    timer: stalled at ffffffffffffffff

The GPU timer was no longer responding normally.

The repeated hexadecimal value is consistent with an
inaccessible or unresponsive device, although it does
not establish why the device became inaccessible.

### 6.3 GPU memory allocation failures

    VMM allocation failed

VMM stands for Virtual Memory Manager.

Once communication with the GPU had failed, Nouveau
also reported failures while attempting to manage
GPU virtual memory.

The kernel stack trace displayed during the failed boot
included several functions associated with this process.

### 6.4 GPU power-state transition failure

The NVIDIA GPU's associated audio controller also
reported:

    Unable to change power state from D3cold to D0,
    device inaccessible

D0 is the fully operational power state of a PCI device.

D3cold is a low-power state in which the device's main
power supply may be removed.

The system was unable to bring the device back into
an operational state.

This further supports the hypothesis that power-state
transitions are involved in the failure.

## 7. The shutdown problem

Before this incident, I had noticed that Orfeas took
an unreasonable amount of time to shut down.

The computer would remain on the Fedora shutdown
splash screen for an extended period.

The collected journal included:

    plymouth-poweroff.service: Failed with result 'timeout'

Plymouth is responsible for displaying the graphical
splash screen during boot and shutdown.

The logs also showed graphics-related failures involving
Nouveau.

Although the exact cause of the Plymouth timeout has
not been confirmed, the unresponsive GPU may have
contributed to the delayed shutdown.

The shutdown problem will therefore be investigated
alongside the graphics problem.

## 8. Investigating the previous kernel

After successfully booting kernel 7.3.6, I searched
the current kernel logs for the errors observed earlier:

    sudo journalctl -k -b \
        -g 'Failed to query GCX|timer: stalled|VMM allocation failed|device inaccessible|WARNING:.*nouveau' \
        --no-pager

Result:

    -- No entries --

Initially, this appeared to suggest that the previous
kernel was unaffected by the Nouveau problem.

However, further investigation revealed something
unexpected.

## 9. The missing NVIDIA GPU

I checked which graphics devices were detected:

    lspci -nnk | grep -EA3 'VGA|3D|Display'

Only the integrated Intel GPU was listed:

    Intel Corporation Alder Lake-P GT1 [UHD Graphics]
    Kernel driver in use: i915

I then inspected the loaded graphics driver modules:

    lsmod | grep -E '^(nouveau|nvidia|i915|xe|nova)'

The Intel graphics modules were present, but neither
Nouveau nor an NVIDIA driver was loaded.

To determine whether Nouveau was missing from the
previous kernel, I checked:

    modinfo -k "$(uname -r)" nouveau | head -n 8

The Nouveau kernel module was present.

Therefore, the absence of the driver was not caused
by a missing Nouveau kernel module.

I then searched specifically for PCI devices belonging
to NVIDIA:

    lspci -nn -d 10de:

The command returned no output.

The vendor ID 10de identifies NVIDIA PCI devices.

This means that the NVIDIA GPU was not being detected
by the operating system at the PCI enumeration level.

It was not simply a case of an NVIDIA GPU being detected
without a working driver.

## 10. Further evidence

I checked the kernel messages for references to the
NVIDIA device and its previous PCI address:

    sudo journalctl -k -b \
        -g '01:00|10de|optimus|switcheroo' \
        --no-pager

Interestingly, PCI address 0000:01:00.0 was now
assigned to the Samsung NVMe storage device.

This indicates that the PCI device enumeration differed
between the two boots.

The Caelestia performance dashboard also displayed
only the integrated Intel GPU.

After another shutdown and startup, the NVIDIA GPU
remained undetected.

However, both startup and shutdown were significantly
faster.

## 11. Understanding the current situation

The evidence currently supports the following observations:

- Nouveau experienced repeated GPU communication failures.
- The initial observed failure involved runtime power
  management.
- The GPU subsequently became inaccessible.
- The previous kernel boots successfully.
- The NVIDIA GPU is currently absent from PCI enumeration.
- The desktop operates normally using Intel graphics.
- Startup and shutdown are significantly faster in the
  current configuration.

However, several questions remain unanswered:

- Is this a regression introduced by kernel 7.3.8?
- Is Nouveau failing to manage the NVIDIA GPU's power state?
- Is GPU firmware or system firmware involved?
- Why is the NVIDIA GPU absent on the previous kernel?
- Is this related to the earlier suspend and resume problem?

The successful boot into kernel 7.3.6 does not prove that
the older kernel has completely resolved the problem,
because the GPU is not currently being detected.

## 12. Temporary working environment

Orfeas is intended to be a portable bioinformatics
workstation, not exclusively a Linux troubleshooting project.

Since I need a reliable system for my studies, Nextflow
training and upcoming internship, I decided to prioritise
system availability.

For the time being, kernel 7.3.6 will serve as the
working environment.

The integrated Intel GPU is sufficient for ordinary
desktop use and CPU-based bioinformatics workflows.

This is a temporary recovery strategy, not a permanent
decision to abandon the NVIDIA GPU.

The following command can be used to configure the
working kernel as the default:

    sudo grubby --set-default \
        /boot/vmlinuz-7.3.6-200.fc44.x86_64

The configured default can be verified with:

    sudo grubby --default-kernel

The newer kernel should remain installed so that it
can be used for controlled troubleshooting.

The default-kernel change has not yet been confirmed.

## 13. Proposed next steps

### A. Establish reliable daily operation

- Retain the currently functional kernel.
- Preserve the existing diagnostic logs.
- Avoid removing the fallback kernel.
- Continue normal work while the system is stable.

### B. Investigate GPU detection

- Determine whether the NVIDIA GPU is detected in Windows.
- Investigate the GPU's disappearance from PCI enumeration.
- Compare device detection between kernel versions.

### C. Test Nouveau runtime power management

Perform a controlled boot of kernel 7.3.8 using the
temporary kernel parameter:

    nouveau.runpm=0

This parameter disables Nouveau's runtime power
management.

The purpose is to test whether avoiding runtime GPU
suspension prevents the communication failure.

It should initially be applied through the GRUB menu
for a single boot rather than permanently.

This experiment has not yet been performed.

### D. Evaluate NVIDIA driver alternatives

Investigate whether the NVIDIA-supported driver provides
better stability for this hardware configuration.

Before changing drivers, evaluate:

- GPU compatibility.
- Fedora package availability.
- Kernel module compatibility.
- Secure Boot requirements.
- Hybrid graphics support.
- Power management behaviour.

Maintain a functional fallback throughout the process.

### E. Revisit suspend and resume

Once the graphics configuration is stable, investigate
whether the previous suspend and resume failures persist.

This may help establish whether The Two-Body Problem
and Orfeas, Not Morfeas share a common cause.

## 14. Current status

| Function | Status |
|---|---|
| Boot using kernel 7.3.6 | Functional |
| Boot using kernel 7.3.8 | Failed during observed attempt |
| Intel GPU | Functional |
| NVIDIA GPU detection | Unresolved |
| NVIDIA acceleration | Unavailable |
| Desktop operation | Functional |
| Shutdown | Significantly improved |
| Suspend and resume | Not yet verified |
| Permanent graphics solution | Pending |

No new graphics drivers have been installed and no
permanent graphics configuration changes have been
made during this investigation.

The system is operational, but the investigation
remains open.