# COE538 — Microprocessor Systems

HCS12 assembly labs and an autonomous eebot robot guidance project for **COE538 at Toronto Metropolitan University**.

**Labs 1–5 were completed individually by Julian Reyes.** The **final project was developed by Julian Reyes, Karl Heaysman, and Mohammed Abdu**. This repository follows the progression from basic assembly and peripheral interfacing to sensor processing and maze navigation.

[Repository structure](#repository-structure) · [Individual labs](#individual-labs) · [Final project](#final-project) · [Contributors](#contributors) · [Design principles](#design-principles) · [Opening the projects](#opening-the-projects)

## Repository structure

```text
COE538_Projects/
├── Lab_1/                     Assembly fundamentals
├── Lab_2/                     Parallel I/O and LCD exercises
│   ├── Part1/                 Three peripheral exercises
│   └── Part2/                 LCD and data display
├── Lab_3/                     A/D conversion and bumper status
├── Lab_4/                     Motor control and timer interrupts
│   ├── Lab4_A1/               Motor direction and enable control
│   └── Lab4_A2/               Timer overflow interrupt exercise
├── Lab_5/                     Robot control using a state machine
├── lib/                       Reusable LCD, A/D, and motor routines
├── Final Project/
│   ├── Final/                 Integrated robot guidance project
│   │   └── Sources/           Main program and supporting routines
│   ├── floortst/              Standalone guider sensor test project
│   └── derivative.inc         Device definitions include
├── Lab_4.zip                  Archived lab project
├── Lab_5.zip                  Archived lab project
└── README.md
```

Each CodeWarrior project contains a `.mcp` project file and a `Sources/` directory. Supporting folders such as `cmd/`, `prm/`, `bin/`, and project-specific `*_Data/` directories hold debugger commands, build configuration, generated outputs, and IDE data. Additional ZIP backups are retained within some lab folders.

## Individual labs

**Author: Julian Reyes**

| Folder | Focus |
| --- | --- |
| [Lab 1](Lab_1/) | Unsigned multiplication, registers, and storing results in memory. |
| [Lab 2](Lab_2/) | Parallel port I/O, keypad/LED interfacing, software delays, and LCD output. |
| [Lab 3](Lab_3/) | A/D conversion, battery voltage display, number conversion, and front/rear bumper status. |
| [Lab 4](Lab_4/) | Motor direction and enable routines, plus timer overflow interrupts for a timed delay. |
| [Lab 5](Lab_5/) | A robot state machine combining movement, timing, bumpers, and display routines. |
| [Shared routines](lib/) | LCD, A/D, and motor control routines developed through the lab work and reused in later projects. |

These labs provided the hardware interfacing and control foundations used in the team project. Course-supplied examples and framework code retain their original attribution in the source files.

## Final project

The **Robot Guidance Challenge** combines calibrated photoresistor readings, bumper input, state logic, motor control, and LCD feedback to guide the eebot through the course maze. The final approach prioritizes right turns and uses small steering corrections to follow the line. A front bumper collision triggers a reverse-and-180° maneuver; the rear bumper stops the robot.

**Final project grade: 100%.** The project brought together the team's sensor processing, calibration, navigation, motor control, and display work into the completed robot guidance system.

Start with [`Final Project/Final/Sources/main.asm`](Final%20Project/Final/Sources/main.asm). After hardware initialization and calibration, the main loop repeatedly calls:

```text
SENSOR_ROUTINE  →  DISPATCHER  →  UPDATE_DISPLAY  →  repeat
```

| Source | Purpose |
| --- | --- |
| [`main.asm`](Final%20Project/Final/Sources/main.asm) | Initialization, sensor routine, STOP/IDLE/RUN dispatcher, navigation decisions, and movement subroutines. |
| [`floor_read.asm`](Final%20Project/Final/Sources/floor_read.asm) | Guider sensor selection, LED control, and averaging four A/D samples per sensor reading. |
| [`Photo_Calibration.asm`](Final%20Project/Final/Sources/Photo_Calibration.asm) | Startup calibration for the individual light sensors and differential sensor pair. |
| [`Sensor2Logic.asm`](Final%20Project/Final/Sources/Sensor2Logic.asm) | Conversion of readings into binary A–D values and a three-way E/F steering value. |
| [`Update_Display.asm`](Final%20Project/Final/Sources/Update_Display.asm) | Battery voltage, sensor readings, logic values, main/motor states, and MPU-alive indicator. |
| [`Motor_CTRL.asm`](Final%20Project/Final/Sources/Motor_CTRL.asm), [`LCD_CTRL.asm`](Final%20Project/Final/Sources/LCD_CTRL.asm), [`ATD_CTRL.asm`](Final%20Project/Final/Sources/ATD_CTRL.asm) | Supporting hardware control and conversion routines. |

The separate [`floortst`](Final%20Project/floortst/) project retains a guider sensor test program for inspecting readings independently of navigation.

## Contributors

The individual labs are Julian's work. Responsibilities for the **team final project** were divided as follows:

| Contributor | Responsibilities |
| --- | --- |
| **Julian Reyes** | Sensor reader, sensor routine, error correction through sample averaging, dispatcher, and state logic. |
| **Karl Heaysman** | Motor subroutines and the update display library. |
| **Mohammed Abdu** | Photo calibration library, code review, and commenting. |

These credits describe each member's project responsibilities. The project also builds on earlier lab routines and course-provided guider examples, including the Peter Hiscocks sensor test code credited in the source.

## Design principles

### Separate sensing, decisions, and output

The main loop expresses the robot's behavior as three subroutine calls: acquire and classify sensor input, dispatch the current state, then update the display. Supporting assembly files keep calibration, sensor acquisition, conversion, and display code organized by purpose. This made the program easier to navigate and debug as it grew.

### Calibrate for the hardware and environment

Startup calibration uses four front-bumper taps to capture **all white**, **all black**, **left black/right white**, and **left white/right black** surfaces. Individual thresholds for A–D and low/high thresholds for E/F account for sensor differences and reduce manual retuning between eebots.

### Filter readings before making decisions

The sensor reader averages four A/D samples using a wider accumulator before dividing by four. This reduces variation in the values passed to the logic routine. Threshold conversion then gives the navigation code simple inputs: `0` or `1` for A–D, and `-1`, `0`, or `1` for E/F.

### Keep navigation logic focused

The team simplified an earlier, more complex control approach into a right-hand maze strategy with line correction and bumper recovery. The dispatcher keeps the main operating states explicit as `STOP`, `IDLE`, and `RUN`, while movement routines carry out the selected action. This approach was sufficient for the connected course maze; it is not a general solution for arbitrary maze layouts.

### Make the robot's behavior visible

The LCD exposes battery voltage, sensor values, classified inputs, and main/motor states during testing. Motor routines update the displayed action before their delay so the screen reflects the maneuver in progress. An MPU-alive LED provides a visible indication that the update loop is running.

### Recognize the timing tradeoff

The final implementation uses fixed delays for movement and checks bumpers in the run-state logic. While a turn routine is delaying, the main loop cannot react to new sensor input. The report identifies interrupt-driven motor timing and a state machine that incorporates the current motor action as improvements for a future version.

## Opening the projects

1. Clone this repository:

   ```bash
   git clone https://github.com/J2006rCorei7/COE538_Projects.git
   ```

2. Open the desired `.mcp` file in **CodeWarrior for HCS12/HC12**. For the integrated final project, open [`Final Project/Final/Final.mcp`](Final%20Project/Final/Final.mcp).
3. Check the target device, include paths, and debugger connection against the course hardware setup. Device includes such as `mc9s12c32.inc` are supplied by the development environment.
4. Build the selected project and use its configured simulator or HCS12 Serial Monitor target as appropriate. Physical sensor calibration and maze navigation require the eebot hardware.

The checked-in binaries and IDE data are retained project artifacts; rebuild from source for your own setup.

## Academic integrity and reuse

This repository documents completed coursework. If you are a TMU student, use it to understand the approach and follow your course's collaboration and academic integrity requirements. Submitting this work as your own may result in a Policy 60 violation.

No license file is currently included in this repository. Original course and third-party source attributions remain in the relevant files.
