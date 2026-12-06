# BRACU Robotics Lab Dataset

Handheld Intel RealSense D435i recordings of the BRACU robotics lab, stored as ROS 2 bags (MCAP).

> The full writeup is coming soon.

## Contents

| Category | Bag | Streams | IR emitter | Length | Size |
|---|---|---|---|---|---|
| `stereo` | `d435i_20261205_232051_bracu_robotics_lab_morning_mild_pop_run1` | IR pair, IMU | off | 4 min 12 s | 3.6 GB |
| `rgbd` | `d435i_rgbd_20261206_001952_bracu_robotics_lab_morning_mild_pop_rgbd_run2` | colour, depth (raw and aligned to colour), IMU | on | 3 min 8 s | 5.7 GB |
| `alternating` | `d435i_alt_20261206_001458_bracu_robotics_lab_morning_mild_pop_bothalt_run1` | IR pair, colour, depth (raw and aligned), IMU | alternating every frame | 3 min 19 s | 8.5 GB |

All image streams are 640×480 at 30 Hz, and the IMU runs at 200 Hz. Every bag also holds camera info, frame metadata, the camera extrinsics and `/tf_static`. In the alternating bag, each IR frame's metadata (`frame_emitter_mode`: 0 = off, 1 = on) says whether the emitter was on.

## Download

The bags are too large for git, so they are attached to the [v1.0 release](https://github.com/bracu-mongoltori/bracu-robotics-lab-dataset/releases/tag/v1.0) in parts of up to 2 GB. Cloning this repository does not download them. To fetch them into their folders:

```bash
git clone https://github.com/bracu-mongoltori/bracu-robotics-lab-dataset.git
cd bracu-robotics-lab-dataset
bash download.sh                 # everything (about 18 GB)
bash download.sh stereo          # or only one category: stereo, rgbd, alternating
```

`download.sh` downloads the parts (resuming interrupted downloads), checks each one, joins them into the original `.mcap` and verifies it against `SHA256SUMS`. Then it deletes the parts. Add `--keep-parts` to keep them. Running it again skips bags that are already complete.

If you downloaded the parts by hand from the release page, put each one in its bag's folder and run:

```bash
bash stitch.sh                   # all bags, or: bash stitch.sh stereo
```

Then play a bag with:

```bash
ros2 bag play dataset/d435i/stereo/d435i_20261205_232051_bracu_robotics_lab_morning_mild_pop_run1
```

## Layout

```
dataset/d435i/<category>/<bag>/
    metadata.yaml      ROS 2 bag metadata
    SHA256SUMS         checksums of the original .mcap and metadata.yaml
    PARTS              sha256, size and file name of each release part
    <bag>_0.mcap       created by download.sh / stitch.sh
```
