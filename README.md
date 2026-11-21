# CASSY Scope

A small Ubuntu/Python oscilloscope GUI for the **Sensor-CASSY 2**.  
It records one trace from channel A or B, displays the signal, estimates its amplitude, fits a sine wave, and saves the data as CSV.

<p align="center">
  <img src="docs/cassy_scope_gui.png" alt="CASSY Scope main window" width="48%">
  <img src="docs/cassy_scope_fit.png" alt="CASSY Scope sine fit example" width="48%">
</p>

## What the program does

The app connects to the Sensor-CASSY 2 through LD's `.NET` API, loaded from Python with `pythonnet` and Mono. It then:

1. scans for the CASSY device,
2. selects the input channel (`A` or `B`) and quantity (`U` for voltage or `I` for current),
3. sets the oscilloscope time step `dt` and the number of samples,
4. records one trace,
5. plots the measured data,
6. optionally computes the amplitude or fits a sine function,
7. saves the data and plot.

## Data and formulas

For a capture with `N` samples and sampling interval `dt`, the program stores

$$
t_i = i \cdot dt, \qquad y_i = \text{measured voltage or current}
$$

The total acquisition time is approximately

$$
T \approx N \cdot dt
$$

and the sampling frequency is

$$
f_s = \frac{1}{dt}.
$$

### Amplitude estimate

The quick amplitude estimate is computed directly from the measured signal:

$$
A \approx \frac{\max(y) - \min(y)}{2}.
$$

This is useful for a clean periodic signal, but it is only an estimate because noise or spikes can affect the maximum and minimum.

### Sine fit

The fitted model is

$$
f(t) = A \cdot \sin(2\pi \cdot B \cdot t + C) + D
$$

where:

- `A` is the fitted amplitude,
- `B` is the frequency in Hz,
- `C` is the phase in radians,
- `D` is the vertical offset.

The program first guesses the parameters from the data:

$$
\begin{aligned}
A_0 &= \frac{\max(y) - \min(y)}{2},\\
D_0 &= \mathrm{mean}(y),\\
B_0 &= \text{dominant FFT frequency of } y - \mathrm{mean}(y),\\
C_0 &= 0.
\end{aligned}
$$

If SciPy is available, it performs a non-linear least-squares fit using `curve_fit`, i.e. it chooses the parameters that minimize

$$
\sum_i \left[y_i - f(t_i)\right]^2.
$$

If SciPy is not available, the program falls back to a robust approximate method: it scans frequencies around the FFT estimate and solves a linear least-squares problem for

$$
y(t) \approx a \cdot \sin(\omega t) + b \cdot \cos(\omega t) + d,
$$

then converts the result back to amplitude and phase:

$$
A = \sqrt{a^2 + b^2}, \qquad C = \mathrm{atan2}(b, a).
$$

## Install / reinstall on Ubuntu 26.04 LTS (all lab users)

**One installation method; copy and paste the entire block into a terminal opened inside the Ubuntu graphical desktop.** Do not run the installer with `sudo`; the script itself requests your sudo password for system-wide steps. It installs under `/opt/cassy`, provides the `cassy-scope` command and an Applications launcher to **every user on the machine**, and pins CASSY Scope to the **current user's** GNOME Dock without changing their other favorites.

The installer always recreates the Python virtual environment (rather than reusing a Python 3.12/3.13 environment after upgrading to Python 3.14). Running it again performs a fresh reinstall. It installs Python.NET **3.2.1**, NumPy, Matplotlib and SciPy in the virtual environment; Tkinter and Mono come from Ubuntu packages. On Ubuntu 26.04, the installer uses **`mono-devel`**, which provides the embeddable `libmonosgen-2.0.so` library required by Python.NET and also installs `mono-runtime` and `mono-libraries`. The former installer used only the runtime packages and failed with `RuntimeError: Could not find libmono`. No `libcanberra-gtk-module` installation is needed.

```bash
sudo apt update
sudo apt install -y git
tmpdir="$(mktemp -d)"
git clone --depth 1 https://github.com/maxlpld/cassy-scope.git "$tmpdir/cassy-scope" && bash "$tmpdir/cassy-scope/install.sh"
rm -rf "$tmpdir"
```

After installation, **unplug and reconnect Sensor-CASSY 2** to apply the USB rule. Open **CASSY Scope** from the Dock / Applications menu, or from a **graphical desktop terminal**:

```bash
cassy-scope
```

Dock favorites are per-user, so other lab accounts can launch the installed application from Applications and choose **Add to Favorites** on their own GNOME Dock. The installer can only pin it for the logged-in user.

### Troubleshooting

The installer performs a basic import and DLL-loading check before reporting success (this check does **not** test the physical CASSY device). If it fails, include the **full installer output** when reporting the problem.

If you are recovering from a previous installation that stopped at `RuntimeError: Could not find libmono`, **run the full installation block again**. The fixed installer installs `mono-devel` before checking Python.NET, then finishes the desktop and USB setup.

If you see `_tkinter.TclError: no display name and no $DISPLAY environment variable`, you launched from a terminal without a graphical display (e.g., SSH). Log into the Ubuntu desktop, open a terminal from GNOME, and run `cassy-scope` there. This is not a missing Python package.

If the device is not detected, reconnect it and check:

```bash
ls -l /dev/ldusb*
ls -l /dev/ttyACM*
```

(The glob commands can print "No such file" when a device node is not present.)

## Saving results

The default output folder is:

```bash
~/CASSY
```

The app can save:

- a CSV file with columns `t,y`,
- a small JSON metadata file with `dt`, sample count, channel, and quantity,
- a PNG image of the current plot.

## Quick test without the GUI

If the GUI does not detect the device, first test the low-level capture script:

```bash
/opt/cassy/.venv/bin/python /opt/cassy/test_scan_capture.py
```

Useful checks are:

```bash
ls -l /dev/ldusb0
ls -l /dev/ttyACM*
ls -l /opt/cassy/lib/*.dll
```

If no device is found, unplug and replug the Sensor-CASSY 2, then try again.

## Uninstall (Ubuntu 26.04)

Copy and paste the entire block **as your regular user**. This removes CASSY Scope, its dedicated virtual environment, terminal launcher, desktop entry, icon and CASSY-specific udev rule. It also unpins CASSY Scope from the **current user's** GNOME Dock. Saved measurements in `~/CASSY` and shared system-wide packages installed by apt are **not** deleted.

```bash
sudo apt update
sudo apt install -y git
tmpdir="$(mktemp -d)"
git clone --depth 1 https://github.com/maxlpld/cassy-scope.git "$tmpdir/cassy-scope" && bash "$tmpdir/cassy-scope/uninstall.sh"
rm -rf "$tmpdir"
```

