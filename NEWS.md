# dv.tables 0.6.1-9004

* `mod_hierarchical_count_table`:
  * Faster basic table computation.

# dv.tables 0.6.1-9003

* `mod_summary_table`:
  * Messages from caught warnings/errors are shown in an info icon tooltip next to the affected value.

# dv.tables 0.6.1-9002

* `mod_hierarchical_count_table`:
  * Faster table rendering.

# dv.tables 0.6.1-9001

* `mod_hierarchical_count_table`:
  * Total placed in first column position for worst value event group variable, otherwise last column position.

# dv.tables 0.6.1-9000

* `mod_hierarchical_count_table`:
  * Implement worst value processing on event group variable.
  * Allow total to be displayed for event group variable.

# dv.tables 0.6.1

* `mod_Tplyr_table`:
  * update check if metadata was set in build function

# dv.tables 0.6.0

* `mod_summary_table`:
  * The application can be set up to create new categories for grouping variables based on analysis dataset variable
    flags, e.g. last value on treatment category.
  * Fix issue when global filtering has been applied to a grouping variable of the population dataset then factor levels
    in the analysis data need to correspond to this.

* `mod_hierarchical_count_table`:
  * Implement grouping by population flags.
  * Allow up to 2 levels of grouping (previously limited to 1 level) by population dataset variables.
  * Add new argument to allow the specification of the text to be displayed in the table row for participants with
    any event. The default has been set to "Participants with any event" (previously "Subjects with any event").

# dv.tables 0.5.0

* New module `mod_summary_table` that provides numerical and categorical analysis.

* `mod_hierarchical_count_table`:
  * Add optional SMQ source-variable derivation as a hierarchy.
  * Add optional UDAEC category derivation from SMQ source variables and/or
    preferred terms (`pt_var` and `pt_values`).
  * Add category filtering for selected SMQ or UDAEC hierarchy levels.
  * Allow up to 4 levels of hierarchical variables.
  * Show variable labels rather than variable names in the information above the table.
  * Display count of "0" when `n = 0`, instead of em dash.
  * Display time at risk and incidence rate when `n = 0`, instead of em dash.
  * `mod_hierarchical_count_table` hides rows below a given minimum percentage. Adds new argument `default_min_percent`.
  * Add scrollbar to options dropdown to avoid truncation in short window space.
  * Add progress bar shown during table generation.

* `mod_Tplyr_table`:

  * Add new arguments from `dv.listings` module
  * Enable pagination for Tplyr tables
  * [NOT USER-FACING] CSS tweak to container of dv.listings Tplyr_table.
  * [NOT USER-FACING] Provide `afmm` to newer version of `dv.listings::check_review_parameter`

# dv.tables 0.4.1

* [NOT USER-FACING] Update test snapshots because of new version of dependencies

# dv.tables 0.4.0

* [Tplyr_table module] added option for Tabs layout (default is dropdown selector)
* [Tplyr_table module] remove drop empty levels; moved to dv.manager
* [Tplyr_table module] bug fix; PaPo jumping
* Update screenshots.
* Replace `hidden` class for `d-none`
* Relayout table. Reduce main header size and align cells to baseline.
* Add functionality to optionally apply sub-grouping by a variable from the events data.
* Reorganise parameter documentation for hierarchical count table functions.
* Clarify use of time at risk related arguments in documentation for mod_hierarchical_count_table.

# dv.tables 0.3.0

* Retain dash fill-in for RTF downloads
* Add time-at-risk functionality
* Fix application error when clicking on a cell with no event counts
* Move options into a drop-down box
* Tplyr_table module, Add titles to the outputs
* Remove pharmaverseadam dependency
* Provide early error feedback for the review parameter of mod_Tplyr_table

# dv.tables 0.2.0

* Add Tplyr_table module 

# dv.tables 0.1.0

* Add jumping functionality
* Implement label truncation
* Implement functionality to download to Word (.rtf) format
* Allow subsetting of hierarchy and group variables drop-down list through module argument
* Remove subject identifier variable from hierarchy and group variables drop-down list
* Alert when group selection also selected in hierarchy
* Allow a maximum of 2 hierarchy variable selections

# dv.tables 0.0.3

* Add table download button

# dv.tables 0.0.2

* Solves minor documentation issues.
* Removes support for data dispatchers.
* Provides early feedback for module misconfiguration.

# dv.tables 0.0.1

* hierarchical_count_table.
