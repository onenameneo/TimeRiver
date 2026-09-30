## ADDED Requirements

### Requirement: Compact period distribution
The app SHALL name the navigation entry and page “复盘” and show a category ring with a recorded-duration center and compact category list, using full-period denominators and completed entries only.

#### Scenario: Recorded and remaining portions
- **WHEN** a day contains 6 hours of completed work and an active timer
- **THEN** work occupies 25% of the ring, the center shows 6 hours, and the timer is excluded with a neutral explanation of the remaining portion

#### Scenario: Empty period
- **WHEN** the selected period has no completed entries
- **THEN** a neutral ring and zero duration appear and the user can still write a reflection

#### Scenario: Details and corrections
- **WHEN** the user opens a category and edits a record
- **THEN** the existing detail path remains available and the ring and totals update

### Requirement: Automatically saved period notes
The app SHALL offer one optional multiline note per period type and local period start date, save edits automatically, and restore notes when revisiting a period or reopening the app.

#### Scenario: Switching periods while editing
- **WHEN** the user types into a day note then immediately switches to a week or another day
- **THEN** the original note stays associated with its original day and is restored on return without overwriting the new period

#### Scenario: Clearing a note
- **WHEN** the user clears a previously saved note and reopens the period
- **THEN** the note remains empty

#### Scenario: Save failure
- **WHEN** persistence fails
- **THEN** the editor retains its text, shows a failure state and offers retry without claiming the note was saved

### Requirement: Secondary statistics remain accessible
The app SHALL place week/month trends and optional goal statistics after the note in a collapsed auxiliary section, preserving their detail navigation.

#### Scenario: No goals
- **WHEN** the user has no goals
- **THEN** the ring, categories and notes remain fully usable without creating a goal

#### Scenario: Open more statistics
- **WHEN** a user expands more statistics in a week or month
- **THEN** daily trends and available goal investments can be viewed
