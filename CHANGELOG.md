# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

### Added

- Add a statistics overview to country pages: living, extinct, endemic, and threatened species, species by order and family, IUCN status, biogeographic realms, and the countries sharing the most species. Species and the classification have their own tabs, and species can be searched by column and filtered with rules.
- Select a country on a map, or its name on species, taxon, and statistics pages, to open its page.

### Removed

- Remove the "Known and predicted" measure from spatial statistics. The distribution picker already filters by known and predicted.

### Fixed

- Replace an installed database that was built with an older schema. It made images fail to load with "no such table: milHybridParent".

## [1.7.1] 2026-12-05

### Changed

- Tap an order, family, or genus in the Explore list view to open its page. The arrow button is removed.

## [1.7.0] 2026-12-04

### Added

- Add the November 2026 release of the Mammal Image Library (MIL v2026-11-30).
- Label hybrid images. Images MIL names as a cross now appear on both parent species' pages and in the gallery, marked "Hybrid"; images that may be hybrids are marked "Possible hybrid". The gallery has a Hybrids filter.
- Add a home button to higher taxon, species, statistic table, and country pages to return to the home screen from deep links.
- Add a full screen button to the distribution, species by country, and GBIF occurrence maps.

### Fixed

- Fit maps to the range or records when they open on iOS, instead of showing the whole world until recentered.
- Show "Mammal Diversity" as the app name on macOS.
- Fix a crash on launch on Android.
- Fix layout errors on the setup screen on Android.

### Chores

- Update Gradle to 9.9.2.
- Build the snap from source in its own environment.
- Update dependencies.

## [v1.6.2] - 2026-11-22

### Added

- Add the October 2026 release of the Mammal Image Library (MIL v2026-10-31.2).

### Changed

- Improve the GBIF occurrence map.

### Chores

- Fetch the latest MDD and MIL data automatically when generating the bundled database.
- Update Gradle.

## [v1.6.1] - 2026-10-28

### Changed

- Page statistic tables with fixed headers and page controls.
- The image count on the home page now opens the image gallery.
- Clean the welcome screen, setup screen, and layouts.

### Fixed

- Fix a blank screen on launch on iOS 27.
- Replace the local database with the bundled one after each app update.

### Chores

- Update Rust to 1.99.1 and edition 2024.

## [v1.6.0] - 2026-10-27

### Added

- Add higher taxon pages.
- Show species-level taxonomic changes of each MDD release on the home page.
- Add a synonym table to the statistics.
- Add rule-based filters to search and statistic tables.
- Support Excel (`.xlsx`) exports.
- Navigate from the home page statistics to the related pages.
- Show Crossref work types (e.g., journal article, book chapter) in external resources.

### Changed

- Link release notes and taxonomic changes to the MDD website.
- Replace MapLibre with flutter_map on desktop.
- Improve color accessibility.
- Clean UI.

### Fixed

- Fix the order rank.

### Chores

- Update dependencies.

## [v1.5.0] - 2026-10-04

### Added

- Species page includes richer information from external resources including GBIF occurrances, NCBI genbank, and Crossref.
- Add September 2026 release of the Mammal Image Library (MIL).

## [v1.4.2] - 2026-09-12

### Fixed

- Fix pie chart sizing on small screens.

## [v1.4.1] - 2026-09-10

### Fixed

- Fix map failing to render on Android.

### Chores

- Update Windows and Linux builds.
- Update dependencies.

## [v1.4.0] - 2026-09-10

### Added

- Add August 2026 release of the Mammal Image Library (MIL).
- Replace the distribution map with MapLibre and new map layers.
- Add table views for all statistics with multi-format export support.
- Make chart sizes consistent and improve chart colors for accessibility.

### Chores

- Migrate to native assets and upgrade Rust dependencies.
- Update dependencies.

## [v1.3.0] - 2026-08-01

### Added

- Add MIL Image Gallery tab featuring searchable MIL images with full-screen metadata and attribution viewer.
- Add total synonym and image counts to the home page statistics overview section.
- Add app release remarks to the Release Notes page.
- Improve design.
- Incremental MDD v2.5 updates.

## [v1.2.0] - 2026-07-21

### Added

- Incremental MIL image updates
- Add country table

### Chores

- Update dependencies

## [v1.1.1] - 2026-06-23

### Fixed

- Match the display and formatting of synonyms with the website.
- Match the app color scheme with the website.
- Clean up the "Name Usages" display on synonym section.

## [v1.1.0] - 2026-06-14

### Added

- Allow text selection for taxonomy and synonym sections.
- Display proportion of type kind and identify species with the most names and synonyms.
- Implement type locality search.
- Add known and predicted distribution to the map and allow users to center the map.

### Fixed

- Fix transparency issues.
- Fix species query and order results by species instead of epithet.
- Fix padding issues and links on Android.
- Fix the source code URL.
- General text cleanups.

## [v1.0.0] - 2026-06-12

- First stable release.
