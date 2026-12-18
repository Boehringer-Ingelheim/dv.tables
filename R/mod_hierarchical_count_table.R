EC <- poc(
  ID = poc(
    TABLE = "table",
    DROP_MENU = "drop_menu",
    HIERARCHY = "hierarchy",
    GRP = "group",
    POP_FLAG_VARS = "pop_flag_vars",
    POP_FLAGS_AFTER_GROUPS = "pop_flags_after_groups",
    MIN_PERCENT = "min_percent",
    REMOVE_ROWS_UNDER_MIN_PERCENT = "remove_rows_under_min_percent",
    TOTAL_FLAG = "total",
    EVENT_GROUP = "event_group",
    RISK_FLAG = "time_at_risk",
    EVENT_DATE = "event_date",
    ORIGIN_DATE = "origin_date",
    CENSOR_DATE = "censor_date",
    EVENT_DATE_LBL = "event_date_label",
    ORIGIN_DATE_LBL = "origin_date_label",
    CENSOR_DATE_LBL = "censor_date_label",
    TAB_DOWNLOAD = "table_download",
    RENDER_COMPLETION_CALLBACK = "render_completion_callback",
    SMQ = "smq",
    SMQ_UI = "smq_ui",
    SMQ_DIV = "smq_div"
  ),
  LBL = poc(
    DROP_MENU = "Options",
    HIERARCHY = "Event count by",
    GRP = "Group by",
    POP_FLAG_VARS = "Population flags:",
    POP_FLAGS_AFTER_GROUPS = "Move after group variables",
    MIN_PERCENT = "Minimum %",
    REMOVE_ROWS_UNDER_MIN_PERCENT = "Remove rows under minimum %",
    TOTAL_FLAG = "Total",
    EVENT_GROUP = "Event group by",
    RISK_FLAG = "Time at Risk",
    EVENT_DATE = "Event Date",
    ORIGIN_DATE = "Origin Date",
    CENSOR_DATE = "Censor Date",
    TAB_DOWNLOAD = "table_download"
  ),
  INFO = poc(
    HIERARCHY = "Up to 4 selections allowed",
    GRP = "Up to 2 selections allowed",
    EVENT_GROUP = "Selection from event data",
    EVENT_DATE = "Events with missing dates will be dropped",
    ORIGIN_DATE = "Events occurring before origin date will be dropped",
    CENSOR_DATE = "Events occurring after censor date will be dropped",
    RISK_FLAG = paste(
      "Event date, origin date and censor date must be provided; data with",
      "missing dates will be excluded from time at risk analysis.",
      sep = "\n"
    )
  ),
  WARN = poc(
    REQ_TIME_AT_RISK = "Required for Time at Risk"
  ),
  MSG = poc(
    VALIDATE = poc(
      NO_GRP = "No group selected",
      NO_HIERARCHY = "No hierarchy selected",
      NO_MIN_PERCENT = "Minimum percent must be between 0 and 100",
      NO_TABLE_ROWS = "Table dataset has 0 rows",
      NO_POP_ROWS = "Population dataset has 0 rows",
      VAR_OVERLAP = "Variable has been selected in more than one selection",
      ORIG_AFTER_CENSOR = "One or more origin dates are after non-missing censor date",
      EVENT_ORIG_CLASH = "Event date must not be the same as origin date",
      EVENT_CENSOR_CLASH = "Event date must not be the same as censor date",
      ORIG_CENSOR_CLASH = "Origin date must not be the same as censor date",
      NO_EVENT_DATE = "No event date selected",
      NO_ORIGIN_DATE = "No origin date selected",
      NO_CENSOR_DATE = "No censor date selected",
      EVENT_GRP_CLASH = "Event group selection cannot be used in hierarchy"
    )
  ),
  VAL = poc(
    SPECIAL_CHAR = "\u001D", # For naming and processing hierarchy levels
    TOTAL = "__TOTAL__",
    EVT_TOTAL = "__EVT_TOTAL__"
  ),
  CONST = poc(
    MAX_HIERARCHY = 4,
    INCLUDE_EMPTY_ROWS_IN_OUTPUT = TRUE
  )
)

#' Perform count and time at risk analysis on hierarchical data
#'
#' @param event_df `data.frame`
#' A data frame containing the event data. It should have columns corresponding to subjects,
#' hierarchy levels, and group variables.
#'
#' @param pop_df `data.frame`
#' A data frame containing the population data. It must have columns corresponding to subjects and group variables.
#'
#' @param hierarchy `character(1+)`
#' A character vector of column names from `event_df` to use as the hierarchy.
#'
#' @param group_var `character(1)`
#' A string representing the column name in `pop_df` used for grouping the population data.
#'
#' @param subjid_var `character(1)`
#' A string representing the subject identifier column name. This column must be present in both `event_df` and
#' `pop_df`.
#'
#' @param event_group_var `character(1)`
#' A string representing the column name in `event_df` used for grouping the event data.
#'
#' @param worst_event_group `logical(1)`
#' A logical indicating whether to take the worst value of the event group.
#'
#' @param origin_date_var `character(1)`
#' A string representing the column name in `pop_df` holding the origin date.
#'
#' @param censor_date_var `character(1)`
#' A string representing the column name in `pop_df` holding the censor date.
#'
#' @param event_date_var `character(1)`
#' A string representing the column name in `event_df` holding the event date.
#'
#' @return A data frame loosely based on ADaM ADTTE format, with count and time at risk analysis for all hierarchy
#' levels.
#'
#' @keywords internal
create_adtte <- function(event_df,
                         pop_df,
                         hierarchy = character(),
                         group_vars,
                         subjid_var,
                         event_group_var,
                         worst_event_group,
                         origin_date_var,
                         censor_date_var,
                         event_date_var) {

  # Flag when event group has been specified
  has_event_group <- !is.null(event_group_var) && length(event_group_var) > 0L

  # Flags when time at risk dates are specified for population and event data frames
  has_origin_dt <- !is.null(origin_date_var) && length(origin_date_var) > 0L
  has_censor_dt <- !is.null(censor_date_var) && length(censor_date_var) > 0L
  has_event_dt <- !is.null(event_date_var) && length(event_date_var) > 0L

  # Define column names for columns creating in function
  hier_lvl_col <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
  time_at_risk_col <- paste0(EC$VAL$SPECIAL_CHAR, "time_at_risk")
  censor_col <- paste0(EC$VAL$SPECIAL_CHAR, "censor")
  evt_cens_date_col <- paste0(EC$VAL$SPECIAL_CHAR, "evt_cens_date")

  # Expand population data with event group if specified
  if (has_event_group) {
    evt_grp_levels <- levels(event_df[[event_group_var]])

    evt_grp_df <- stats::setNames(as.data.frame(as.factor(evt_grp_levels)), event_group_var)
    pop_df <- merge(pop_df, evt_grp_df, by = NULL)

    # Merge corrupts factor level order, so need to reapply it!
    pop_df[[event_group_var]] <- factor(pop_df[[event_group_var]], levels = evt_grp_levels)
  }

  # Initialise data frame to hold results from different hierarchy levels
  bind_adtte <- NULL

  # Loop over hierarchy levels, including totals dealt with as level 0
  for (hierarchy_level in 0L:length(hierarchy)) {

    hierarchy_cols <- hierarchy[0L:hierarchy_level]

    # Remove rows where hierarchy value is NA in any processed hierarchy columns
    subset_event_df <- event_df[stats::complete.cases(event_df[, hierarchy_cols]), ]

    # For each hierarchy group, only keep first event occurrence
    if (worst_event_group) {
      subset_event_df <- subset_event_df |>
        dplyr::group_by(dplyr::across(dplyr::all_of(c(subjid_var, hierarchy_cols)))) |>
        dplyr::slice_max(order_by = .data[[event_group_var]], n = 1, with_ties = FALSE) |>
        dplyr::ungroup()
    } else if (has_event_dt && nrow(subset_event_df) > 0L) {
      subset_event_df <- subset_event_df |>
        dplyr::group_by(dplyr::across(dplyr::all_of(c(subjid_var, hierarchy_cols, event_group_var)))) |>
        dplyr::summarise(!!event_date_var := min(.data[[event_date_var]]), .groups = "drop")
    } else {
      subset_event_df <- subset_event_df |>
        dplyr::group_by(dplyr::across(dplyr::all_of(c(subjid_var, hierarchy_cols, event_group_var)))) |>
        dplyr::slice(1L) |>
        dplyr::ungroup()
    }

    # Identify records with events before merging onto all hierarchy combinations
    subset_event_df[[censor_col]] <- FALSE

    # Expand population data using grid of hierarchy combinations to create base records for ADTTE ----

    if (hierarchy_level != 0L) {
      hierarchy_grid <- unique(subset_event_df[, hierarchy_cols, drop = FALSE])
      adtte <- dplyr::cross_join(pop_df, hierarchy_grid)
    } else {
      adtte <- pop_df
    }

    # Merge event dates onto base records of ADTTE ----

    adtte <- dplyr::left_join(adtte, subset_event_df, by = c(subjid_var, hierarchy_cols, event_group_var))

    # Derive time at risk variables ----

    if (has_event_dt && has_censor_dt && has_origin_dt) {
      adtte[[evt_cens_date_col]] <- pmin(adtte[[event_date_var]], adtte[[censor_date_var]], na.rm = TRUE)
      adtte[[time_at_risk_col]] <- as.numeric(adtte[[evt_cens_date_col]] - adtte[[origin_date_var]] + 1)
    }

    adtte[[censor_col]][is.na(adtte[[censor_col]])] <- TRUE

    # Some ADTTE variables are not required for purpose of app, so only keep necessary ones
    adtte <- adtte |>
      dplyr::select(dplyr::any_of(c(subjid_var, event_group_var, hierarchy_cols, group_vars,
                                    time_at_risk_col, censor_col)))

    # Add hierarchy level to data
    adtte[[hier_lvl_col]] <-
      if (nrow(adtte) > 0L) {
        hierarchy_level
      } else {
        integer(0L)
      }

    bind_adtte <- dplyr::bind_rows(bind_adtte, adtte)
  }

  # Return from function ----

  return(bind_adtte)
}

#' Computes an event table with subject counts and percentages
#'
#' @param event_df `data.frame`
#' A data frame containing the event data. It should have columns corresponding to subjects,
#' hierarchy levels, and group variables.
#'
#' @param pop_df `data.frame`
#' A data frame containing the population data. It must have columns corresponding to subjects and group variables.
#'
#' @param hierarchy `character(1+)`
#' A character vector of column names from `event_df` to use as the hierarchy.
#'
#' @param group_vars `character(1)`
#' A character vector of column names from `pop_df` used for grouping the population data.
#'
#' @param subjid_var `character(1)`
#' A string representing the subject identifier column name. This column must be present in both `event_df` and
#' `pop_df`.
#'
#' @param pop_flag_vars
#' A vector of names of population flag variables from `pop_df`.
#'
#' @param event_group_var `character(1)`
#' A string representing the column name in `event_df` used for grouping the event data.
#'
#' @param origin_date_var `character(1)`
#' A string representing the column name in `pop_df` holding the origin date (optional).
#'
#' @param censor_date_var `character(1)`
#' A string representing the column name in `pop_df` holding the censor date (optional).
#'
#' @param event_date_var `character(1)`
#' A string representing the column name in `event_df` holding the event date.
#'
#' @param total `logical(1)`
#' A logical indicating whether to add a total group column.
#'
#' @param total_group_val `character(1)`
#' A string representing the value to assign to the `group_var` column for totals.
#'
#' @param event_group_total_val `character(1)`
#' A string representing the value to assign to the `event_group_var` column for totals.
#'
#' @param compute_risk `logical(1)`
#' A logical indicating whether to calculate time at risk and incidence rate.
#'
#' @param any_event_text `character(1)`
#' A string specifying the text to be displayed in the table row for participants with any event.
#'
#' @return A list containing:
#' - `df`: A data frame with the processed event data, including counts and percentages.
#' - `meta`: A list of metadata:
#'   - `hierarchy`: A vector of hierarchy variable names.
#'   - `group_vars`: A vector of group variable names.
#'   - `pop_flag_vars`: A vector of population flag variable names.
#'   - `event_group_var`: A string indicating the event group variable name.
#'   - `event_group_vals`: A vector of event group values.
#'   - `worst_event_group`: A logical indicating whether the worst value of the event group is taken.
#'   - `total_vars`: A vector of variable names that will have a total column displayed in the table.
#'   - `total_group_val`: A string indicating the label for the total group column.
#'   - `event_group_total_val`: A string indicating the label for the event group total column.
#'   - `denom_df`: A data frame of population group denominator data.
#'   - `table_type`: A string, either "frequency" or "time_at_risk", indicating the table type.
#'   - `any_event_text`: A string specifying the text to be displayed in the table row for participants with any event.
#'   - `warning_message`: A string indicating a warning message to be raised by shiny::validate.
#'
#' @keywords internal
compute_events_table <- function(event_df,
                                 pop_df,
                                 hierarchy = NULL,
                                 group_vars = NULL,
                                 subjid_var = NULL,
                                 pop_flag_vars = NULL,
                                 event_group_var = NULL,
                                 worst_event_group_vars = NULL,
                                 origin_date_var = NULL,
                                 censor_date_var = NULL,
                                 event_date_var = NULL,
                                 total = TRUE,
                                 total_group_val = "Total",
                                 event_group_total_val = NULL,
                                 compute_risk = FALSE,
                                 any_event_text = "Participants with any event") {

  checkmate::assert_data_frame(event_df, min.rows = 1)
  checkmate::assert_data_frame(pop_df, min.rows = 1)
  checkmate::assert_character(hierarchy, min.chars = 1, min.len = 1)
  checkmate::assert_character(group_vars, min.chars = 1, min.len = 1)
  checkmate::assert_string(subjid_var, min.chars = 1)

  checkmate::assert_character(pop_flag_vars, min.chars = 1, null.ok = TRUE)
  checkmate::assert_character(event_group_var, min.chars = 1, max.len = 1, null.ok = TRUE)
  checkmate::assert_character(worst_event_group_vars, min.chars = 1, null.ok = TRUE)

  checkmate::assert_names(names(event_df), must.include = c(hierarchy, event_group_var, subjid_var))
  checkmate::assert_names(names(pop_df), must.include = c(group_vars, subjid_var))

  lapply(group_vars, function(v) checkmate::assert_factor(pop_df[[v]]))
  lapply(hierarchy, function(v) checkmate::assert_factor(event_df[[v]]))
  checkmate::assert_factor(event_df[[subjid_var]])
  checkmate::assert_factor(pop_df[[subjid_var]])

  # Time at risk dates, if specified, must be on population and event data frames
  checkmate::assert_names(names(pop_df), must.include = c(origin_date_var, censor_date_var))
  checkmate::assert_names(names(event_df), must.include = event_date_var)

  # Check that total group value is a string (required even if total not requested)
  checkmate::assert_string(total_group_val, min.chars = 1)

  # Check that event group total value is a string or NULL
  checkmate::assert_string(event_group_total_val, min.chars = 1, null.ok = TRUE)

  # Flag when event group has been specified
  has_event_group <- !is.null(event_group_var) && length(event_group_var) > 0

  # Flags when time at risk dates are specified for population and event data frames
  has_origin_dt <- !is.null(origin_date_var) && length(origin_date_var) > 0
  has_censor_dt <- !is.null(censor_date_var) && length(censor_date_var) > 0
  has_event_dt <- !is.null(event_date_var) && length(event_date_var) > 0

  # Define column names for columns used in function
  hier_lvl_col <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
  time_at_risk_col <- paste0(EC$VAL$SPECIAL_CHAR, "time_at_risk")
  censor_col <- paste0(EC$VAL$SPECIAL_CHAR, "censor")

  # Prepare population data ----

  subset_pop_df <- pop_df[, c(subjid_var, group_vars, origin_date_var, censor_date_var)]

  # Replace NA values in group var factor with "<NA>" and add associated level
  subset_pop_df[group_vars] <- lapply(subset_pop_df[group_vars], add_na_factor_level)

  # Prepare event data ----

  subset_event_df <- event_df[, c(subjid_var, hierarchy, event_group_var, event_date_var)]

  # Determine the set of event group values and flag if worst value of event group should be derived
  if (has_event_group) {
    # Replace NA values in event group var factor with "<NA>" and add associated level
    subset_event_df[[event_group_var]] <- add_na_factor_level(subset_event_df[[event_group_var]])

    worst_event_group <- event_group_var %in% worst_event_group_vars

    event_group_vals <- levels(subset_event_df[[event_group_var]])
    if (!is.null(event_group_total_val)) {
      # Worst event group totals should appear in first column
      event_group_vals <- if (worst_event_group) {
        c(event_group_total_val, event_group_vals)
      } else {
        c(event_group_vals, event_group_total_val)
      }
    }
  } else {
    event_group_vals <- character()
    worst_event_group <- FALSE
  }

  # Raise warning when origin date is after non-missing censor date (bad data!)
  warning_message <- NULL
  if (has_origin_dt && has_censor_dt) {
    bad_rows <- !is.na(subset_pop_df[[origin_date_var]]) & !is.na(subset_pop_df[[censor_date_var]]) &
      subset_pop_df[[origin_date_var]] > subset_pop_df[[censor_date_var]]
    if (any(bad_rows)) {
      warning_message <- EC$MSG$VALIDATE$ORIG_AFTER_CENSOR
      subset_event_df <- subset_event_df[0, ]
    }
  }

  # Remove rows with missing event dates
  if (has_event_dt) subset_event_df <- subset_event_df[!is.na(subset_event_df[[event_date_var]]), ]

  # Remove events that occur before origin date (implicitly when origin date is missing)
  if (has_origin_dt && has_event_dt) {
    subset_event_df <- subset_event_df |>
      dplyr::left_join(subset_pop_df[, c(subjid_var, origin_date_var)], by = subjid_var) |>
      dplyr::filter(.data[[event_date_var]] >= .data[[origin_date_var]]) |>
      dplyr::select(-dplyr::all_of(origin_date_var))
  }

  # Remove events that occur after non-missing censor date
  if (has_censor_dt && has_event_dt) {
    subset_event_df <- subset_event_df |>
      dplyr::left_join(subset_pop_df[, c(subjid_var, censor_date_var)], by = subjid_var) |>
      dplyr::filter(is.na(.data[[censor_date_var]]) | .data[[event_date_var]] <= .data[[censor_date_var]]) |>
      dplyr::select(-dplyr::all_of(censor_date_var))
  }

  # Prepare subject level analysis data ----

  adtte <- create_adtte(event_df = subset_event_df,
                        pop_df = subset_pop_df,
                        hierarchy = hierarchy,
                        group_vars = group_vars,
                        subjid_var = subjid_var,
                        event_group_var = event_group_var,
                        worst_event_group = worst_event_group,
                        origin_date_var = origin_date_var,
                        censor_date_var = censor_date_var,
                        event_date_var = event_date_var)

  # Report the subjects for which time at risk could not be determined
  if (compute_risk) {
    invalid_rows <- which(is.na(adtte[[time_at_risk_col]]))
    if (length(invalid_rows) > 0) {
      invalid_subjects <- unique(adtte[[subjid_var]][invalid_rows])
      log_inform(paste("Time at risk could not be determined for the following participants:",
                       paste0('"', invalid_subjects, '"', collapse = ", ")), level = "inform")
    }
  }

  # Add rows for group totals (required for ordering) ----

  for (gv in c(group_vars, event_group_var)) {
    if (gv %in% event_group_var) {
      total_val <- EC$VAL$EVT_TOTAL
      # Worst event group totals should appear in first column
      gv_fct_levels <- if (worst_event_group) {
        c(total_val, levels(adtte[[gv]]))
      } else {
        c(levels(adtte[[gv]]), total_val)
      }
    } else {
      total_val <- EC$VAL$TOTAL
      gv_fct_levels <- c(levels(adtte[[gv]]), total_val)
    }

    adtte[[gv]] <- factor(adtte[[gv]], levels = gv_fct_levels)
    total_grp_fct <- factor(total_val, levels = c(levels(adtte[[gv]])))
    total_rows <- adtte
    total_rows[[as.character(gv)]] <- total_grp_fct

    if (gv %in% event_group_var) {
      # Event group processing can lead to censored and uncensored rows. Ensure uncensored rows take precedence over
      # censored rows (dplyr::arrange will take FALSE value before TRUE value).
      total_rows <- total_rows |>
        dplyr::arrange(.data[[censor_col]]) |>
        dplyr::distinct(dplyr::across(dplyr::all_of(c(subjid_var, group_vars, hierarchy, hier_lvl_col))),
                        .keep_all = TRUE)
    } else {
      total_rows <- dplyr::distinct(total_rows)
    }

    adtte <- rbind(adtte, total_rows)
  }

  # Calculate statistics ----

  calc_stats <- adtte |>
    dplyr::mutate(dplyr::across(dplyr::all_of(hierarchy),
                                ~ as.factor(replace(as.character(.), is.na(.), EC$VAL$SPECIAL_CHAR)))) |>

    dplyr::group_by(dplyr::across(dplyr::all_of(c(hierarchy, group_vars, event_group_var, hier_lvl_col))))

  if (compute_risk) {
    # Time-to-event data

    table_type <- "time_at_risk"

    calc_stats <- calc_stats |>

      # Calculate summary stats including time at risk
      dplyr::summarise(.N = sum(!is.na(.data[[time_at_risk_col]])),
                       n = sum(!.data[[censor_col]]),
                       subjid = list(.data[[subjid_var]][.data[[censor_col]] == 0]),
                       time_at_risk = sum(.data[[time_at_risk_col]], na.rm = TRUE) / 365.25,
                       .groups = "drop") |>

      # Calculate incidence rate and percent
      dplyr::mutate(incidence_rate = 100 * .data[["n"]] / .data[["time_at_risk"]],
                    pct = dplyr::if_else(.data[[".N"]] == 0, -Inf, 100 * .data[["n"]] / .data[[".N"]]))
  } else {
    # Basic frequency data

    table_type <- "frequency"

    calc_stats <- calc_stats |>

      # Calculate summary stats
      dplyr::summarise(.N = dplyr::n(),
                       n = sum(.data[[censor_col]] == 0),
                       subjid = list(.data[[subjid_var]][.data[[censor_col]] == 0]),
                       .groups = "drop") |>

      # Calculate percent
      dplyr::mutate(pct = 100 * .data[["n"]] / .data[[".N"]])
  }

  # Fill in population groups that are completely missing from the event data ----

  # Hierarchy base combinations
  hier_base <- calc_stats[c(hierarchy, hier_lvl_col)] |>
    dplyr::distinct()

  # Grid of all possible group variable combinations
  gv_grid <- calc_stats[c(group_vars, event_group_var)] |>
    lapply(\(x) factor(levels(x), levels(x))) |>
    expand.grid(KEEP.OUT.ATTRS = FALSE)

  # Merge every row from group variables grid for each row of hierarchy base combinations
  full_grid <- dplyr::cross_join(hier_base, gv_grid)

  calc_stats <- full_grid |> dplyr::left_join(calc_stats, by = names(full_grid))

  # Identify rows with missing data
  missing_rows <- is.na(calc_stats[["n"]])

  if (length(missing_rows) > 0L) {
    calc_stats[[".N"]][missing_rows] <- 0L
    calc_stats[["n"]][missing_rows] <- 0L
    calc_stats[["pct"]][missing_rows] <- 0
    calc_stats[["subjid"]][missing_rows] <- list(factor())

    if (compute_risk) {
      calc_stats[["time_at_risk"]][missing_rows] <- NA_real_
      calc_stats[["incidence_rate"]][missing_rows] <- NA_real_
    }
  }

  # Extract the denominators for the grouping variables into a data frame
  denom_df <- calc_stats[calc_stats[[hier_lvl_col]] == 0L, c(".N", group_vars)] |>
    dplyr::distinct() |>
    dplyr::mutate(.lookup = do.call(paste, c(dplyr::pick(dplyr::all_of(group_vars)),
                                             sep = EC$VAL$SPECIAL_CHAR)))

  # Get variable names that will have a total column displayed in the table.
  # Currently this is limited to the last group variable (excluding flag group).
  total_vars <- if (total) {
    mod_group_vars <- setdiff(group_vars, ".pop_group")
    mod_group_vars[length(mod_group_vars)]
  } else {
    character()
  }
  # Include event group variable if it has an associated total value
  if (has_event_group && !is.null(event_group_total_val)) total_vars <- c(total_vars, event_group_var)

  # Return from function ----

  res <- list(
    df = calc_stats,
    meta = list(
      hierarchy = hierarchy,
      group_vars = group_vars,
      pop_flag_vars = pop_flag_vars,
      event_group_var = event_group_var,
      event_group_vals = event_group_vals,
      worst_event_group = worst_event_group,
      total_vars = total_vars,
      total_group_val = total_group_val,
      event_group_total_val = event_group_total_val,
      denom_df = denom_df,
      table_type = table_type,
      any_event_text = any_event_text,
      warning_message = warning_message
    )
  )

  res
} 

compute_events_table_kind <- function(event_group_var, compute_risk) {
  # TODO: any piece of code that depends on `table_kind` is a candidate for review 
  res <- "vanilla"
  if (length(event_group_var) > 0) res <- "event group"
  if (isTRUE(compute_risk)) res <- "time at risk"
  return(res)
}

compute_events_table_metadata_for_all_table_kinds <- function(
    event_df,
    pop_df,
    subjid_var,
    hierarchy, 
    group_vars, 
    pop_flag_vars,
    event_group_var,
    worst_event_group_vars,
    total,
    event_group_total_val,
    compute_risk,
    min_percent
) {
  # Get variable names that will have a total column displayed in the table.
  # Currently this is limited to the last group variable (excluding flag group).
  total_vars <- character(0)
  if (isTRUE(total)) total_vars <- tail(setdiff(group_vars, ".pop_group"), n = 1)
  
  event_group_vals <- character(0)
  worst_event_group <- FALSE
  
  table_kind <- compute_events_table_kind(event_group_var, compute_risk)
  
  if (table_kind == "event group") {
    worst_event_group <- (event_group_var %in% worst_event_group_vars)
    
    event_group_var_levels <- levels(add_na_factor_level(event_df[[event_group_var]]))
    event_group_vals <- event_group_var_levels
    if (worst_event_group) event_group_vals <- c(event_group_total_val, event_group_vals) # worst event group on 1st col
    else event_group_vals <- c(event_group_vals, event_group_total_val)
    
    # Include event group variable if it has an associated total value
    if (length(event_group_total_val)) total_vars <- c(total_vars, event_group_var)
  }

  table_type <- "frequency"
  if (compute_risk) table_type <- "time_at_risk"

  # DENOMINATOR DATAFRAME ----
  denom_df <- local({
    checkmate::assert(length(group_vars) > 0)
    
    tabulate_multi_column <- function(df, group_vars) {
      fun <- stats::setNames(list(sum), EC$VAL$TOTAL)
      tab <- do.call(table, c(df[group_vars], useNA = "ifany"))
      
      # match original "<NA>" formatting
      for (i in seq_along(dimnames(tab))) {
        dimnames(tab)[[i]][is.na(dimnames(tab)[[i]])] <- "<NA>"
      }
      
      multi_column_tabulation <- addmargins(tab, FUN = fun, quiet = TRUE)
      res <- as.data.frame(multi_column_tabulation, responseName = ".N")
      res[[".lookup"]] <- do.call(paste, c(res[group_vars], sep = EC$VAL$SPECIAL_CHAR))
      return(res)
    }
    
    res <- tabulate_multi_column(pop_df, group_vars)
    
    if (anyDuplicated(pop_df[[subjid_var]])) {
      checkmate::assert(".pop_group" %in% group_vars)
      # __TOTAL__ counts are potentially off; so we patch them with a table that excludes population flags
      
      group_vars_wo_flags <- setdiff(group_vars, ".pop_group")
      if (length(group_vars_wo_flags)) {
        unique_pop <- unique(pop_df[, c(subjid_var, group_vars_wo_flags)])
        res_unique <- tabulate_multi_column(unique_pop, group_vars_wo_flags)
        
        res_unique_lookup <- paste0(EC$VAL$TOTAL, EC$VAL$SPECIAL_CHAR, res_unique[[".lookup"]])
        pop_flags_below <- (".pop_group" == group_vars[[length(group_vars)]])
        if (pop_flags_below) res_unique_lookup <- paste0(res_unique[[".lookup"]], EC$VAL$SPECIAL_CHAR, EC$VAL$TOTAL)
        
        total_row_indices <- match(res_unique_lookup, res[[".lookup"]])
        res[[".N"]][total_row_indices] <- res_unique[[".N"]]
      } else {
        res[[".N"]][res[[".lookup"]] == EC$VAL$TOTAL] <- length(levels(pop_df[[subjid_var]]))
      }
    }
    
    # match target column order and types
    res[[".N"]] <- as.integer(res[[".N"]])
    res <- res[, c(".N", group_vars, ".lookup")]
     
    return(res)
  })

  res <- list(
    hierarchy = hierarchy,
    group_vars = group_vars,
    pop_flag_vars = pop_flag_vars,
    event_group_var = event_group_var,
    event_group_vals = event_group_vals,
    worst_event_group = worst_event_group,
    total_vars = total_vars,
    total_group_val = "Total",
    event_group_total_val = event_group_total_val,
    denom_df = denom_df,
    table_type = table_type,
    any_event_text = "Participants with any event",
    warning_message = NULL,
    min_percent = min_percent,
    rank_col = paste0(EC$VAL$SPECIAL_CHAR, "rank")
  )
  return(res)
}

compute_events_table_vanilla <- function(
    event_df,
    pop_df,
    subjid_var,
    hierarchy, 
    group_vars, 
    total,
    min_percent,
    remove_rows_under_min_percent
    ) {
  group_var_levels_df <- local({
    group_var_count <- length(group_vars)
   
    group_var_levels <- list()
    for (i in seq_along(group_vars)){
      lev <- levels(addNA(pop_df[[group_vars[[i]]]], ifany = TRUE))
      lev[is.na(lev)] <- "<NA>"
      group_var_levels[[i]] <- lev
    }
    
    group_var_without_pop_group_count <- length(setdiff(group_vars, ".pop_group"))
    if (isTRUE(total) && group_var_without_pop_group_count) { # smuggle total into last group_var
      extend_level_idx <- group_var_count
      if (extend_level_idx > 1 && group_vars[[extend_level_idx]] == ".pop_group") { # pop flags after groups
        extend_level_idx <- extend_level_idx - 1
      }
      
      if (length(group_var_levels[[extend_level_idx]]) == 1) {
        # TODO: Propose to drop this unnecessary column?
      }
      
      if (extend_level_idx > 0) {
        group_var_levels[[extend_level_idx]] <- c(group_var_levels[[extend_level_idx]], EC$VAL$TOTAL)
      }
    }
    
    res <- rev(expand.grid(rev(group_var_levels)))
    names(res) <- group_vars
    return(res)
  })
  
  whole_event_df <- event_df
  
  # The `pop_df` we receive is prefiltered to include only participants with positive population flags
  # We can drop events for all other participants from `event_df` too
  event_df <- local({
    participants_in_pop_df <- unique(pop_df[[subjid_var]])
    events_for_participants_in_pop_df_mask <- (event_df[[subjid_var]] %in% participants_in_pop_df)
    event_df <- event_df[events_for_participants_in_pop_df_mask, ]
  })
 
  # Insert an extra level to allow representing total and subtotal rows
  for (col in hierarchy) levels(event_df[[col]]) <- c(levels(event_df[[col]]), EC$VAL$SPECIAL_CHAR)
  
  collect_hierarchy_events_under <- function(subjid_var, filtered_df, whole_df, hierarchy, depth) {
    hierarchy_taken <- utils::head(hierarchy, depth)
    hierarchy_not_taken <- utils::tail(hierarchy, length(hierarchy) - depth)
    
    subjects <- stats::setNames(
      list(as.character(event_df[[subjid_var]])),
      subjid_var
    )
    
    res <- stats::aggregate(
      x = subjects, by = filtered_df[hierarchy_taken], 
      FUN = function(v) sort(as.character(unique(v))), 
      simplify = FALSE, drop = TRUE
    )
    
    # Rows guaranteed to have no subjects
    if (EC$CONST$INCLUDE_EMPTY_ROWS_IN_OUTPUT && (isFALSE(remove_rows_under_min_percent) || min_percent == 0)) {
      known_combinations <- unique(whole_df[, hierarchy_taken, drop = FALSE])
      res <- merge(known_combinations, res, by = hierarchy_taken, all.x = TRUE)
      na_mask <- is.na(res[[subjid_var]])
      res[[subjid_var]][na_mask] <- list(NULL)
    }
    
    res[hierarchy_not_taken] <- EC$VAL$SPECIAL_CHAR
    
    return(res)
  }
  
  hierarchy_events_by_depth <- vector(mode = "list", length = length(hierarchy) + 1)
  for (depth in 0:length(hierarchy)){
    hierarchy_events_by_depth[[depth + 1]] <- collect_hierarchy_events_under(
      subjid_var, filtered_df = event_df, whole_df = whole_event_df, hierarchy, depth
    )
  }
  
  hierarchy_events <- do.call(rbind, hierarchy_events_by_depth)
  # `hierarchy_events` is now a table of length(hierarchy) + 1 columns, with a vector of subjects per event:
  #                     AEBODSYS               AEDECOD                   USUBJID
  # 1 GASTROINTESTINAL DISORDERS  ABDOMINAL DISCOMFORT               01-704-1065
  # 2 GASTROINTESTINAL DISORDERS        ABDOMINAL PAIN  01-713-1209, 01-716-1311
  # ...
  #
  # Below we add the "Group by" columns
  
  add_groups <- function(events, levels, pop) { # TODO: Benchmark; move outside; test
    res <- events
    level_combinations_s <- do.call(paste, c(levels, sep = EC$VAL$SPECIAL_CHAR))
    column_index_preceding_level_combination_columns <- ncol(res)

    em_dash <- "\u2014"
    # new column for each level combination
    default_count_s <- "0" 
    if (min_percent > 0) default_count_s <- em_dash
    empty_col <- list(list(count = default_count_s, subjid = character(0))) 
    for (level_comb in level_combinations_s) res[[level_comb]] <- empty_col
    
    group_cols <- names(levels)
    sorted_subject_ids <- as.character(pop[[subjid_var]])
    x <- setNames(list(sorted_subject_ids), subjid_var)
    
    subjects_per_combination <- aggregate(
      x = x,
      by = pop[group_cols],
      FUN = list,
      drop = FALSE # TODO: wasteful?
    )
   
    if (length(group_cols) == 1) {
      total_row <- data.frame(EC$VAL$TOTAL)
      names(total_row) <- group_cols
      total_row[[subjid_var]] <- list(sorted_subject_ids)
      subjects_per_combination <- rbind(subjects_per_combination, total_row)
    } else {
      stopifnot(length(group_cols) > 1)
      
      column_index_for_total <- length(group_cols)
      if (group_cols[[column_index_for_total]] == ".pop_group") {
        column_index_for_total <- column_index_for_total - 1
      }
      
      partial_totals <- aggregate(
        x = x,
        by = pop[group_cols[-column_index_for_total]],
        FUN = list,
        drop = FALSE
      )
      
      partial_totals[[group_cols[column_index_for_total]]] <- EC$VAL$TOTAL
      partial_totals <- partial_totals[c(group_cols, subjid_var)]
      
      subjects_per_combination <- rbind(subjects_per_combination, partial_totals)
    }
    
    levels_merged <- merge(x = levels, y = subjects_per_combination, by = group_cols, all.x = TRUE, sort = FALSE)
    levels_merged_subject_ids <- levels_merged[[subjid_var]]
    subject_ids_per_event_row <- events[[subjid_var]]
    
    keep_row_mask <- rep(FALSE, nrow(res))
    for (i_row in seq_len(nrow(events))){
      subjects_allowed_on_this_row <- subject_ids_per_event_row[[i_row]]
      if (length(subjects_allowed_on_this_row) == 0) next
    
      keep_row <- FALSE
      
      for (i_col in seq_along(level_combinations_s)){
        col_cand <- levels_merged_subject_ids[[i_col]] # column candidates
        chosen <- col_cand[match(col_cand, subjects_allowed_on_this_row, 0L) > 0L] # cheaper than `intersect(col, allowed)`
        chosen_count <- length(chosen)
        if (chosen_count) {
          percent <- 100 * chosen_count / length(col_cand)
          count_s <- em_dash
          if (percent >= min_percent) {
            count_s <- sprintf("%d ( %.2f %%)", chosen_count, percent)
            keep_row <- TRUE
          }

          res[[column_index_preceding_level_combination_columns + i_col]][[i_row]] <- list(count = count_s, subjid = chosen)
        }
      }
      keep_row_mask[[i_row]] <- keep_row
    }
    
    if (isTRUE(remove_rows_under_min_percent)) {
      res <- res[keep_row_mask, , drop = FALSE]
    }
    
    return(res)
  }
  
  hierarchy_events <- add_groups(hierarchy_events, group_var_levels_df, pop_df)
  
  # Sort `hierarchical_events` by descending subject count within hierarchy levels
  sort_indices <- local({
    # `sort_list` alternates cumulative counts and level names to break ties:
    # -count_1, cat_1, -count_12, cat_2, -count_123, cat 3, -count_1234, cat 4
    sort_list <- rep(list(NULL), 2L * length(hierarchy))
    for (i in seq_along(hierarchy)) {
      cumulative_group_count <- do.call(
        stats::ave,
        list(
          x = hierarchy_events[[subjid_var]],
          unname(hierarchy_events[hierarchy[seq_len(i)]]),  # grouping vars (passed through `...`)
          FUN = function(x) length(unique(unlist(x)))
        )
      )
      
      sort_list[[2L * i - 1L]] <- -as.integer(cumulative_group_count)       # numerical descending
      sort_list[[2L * i]] <- as.character(hierarchy_events[[hierarchy[i]]]) # alphabetical ascending # TODO: consider level order instead
    }
    return(do.call(order, sort_list))
  })
  hierarchy_events <- hierarchy_events[sort_indices, ]
  row.names(hierarchy_events) <- NULL # information about the original order of rows is unimportant, so we drop it
  
  lvl <- length(hierarchy) - as.integer(rowSums(hierarchy_events[hierarchy] == EC$VAL$SPECIAL_CHAR))
  
  level_col_name <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
  hierarchy_events[[level_col_name]] <- lvl
  
  # TODO: remove rank-related code, as it's only necessary for `sort_wider_formatter_events_table`
  if (FALSE) {
    rank_col_name <- paste0(EC$VAL$SPECIAL_CHAR, "rank")
    hierarchy_events[[rank_col_name]] <- seq_len(nrow(hierarchy_events))
  }
 
  level_combinations_s <- do.call(paste, c(group_var_levels_df, sep = EC$VAL$SPECIAL_CHAR))
  final_column_order <- c(hierarchy, level_col_name, 
                          # rank_col_name,  # TODO: Remove
                          level_combinations_s)
  
  hierarchy_events <- hierarchy_events[, final_column_order]
  
  return(hierarchy_events)
}

#' Provide hierarchy ordering based on descending counts and alphabetical values
#'
#' @param d `list`
#' A list returned from `compute_events_table()` containing the event data and metadata.
#'
#' @return A data frame with the event data sorted by subject counts within each hierarchy level.
#'
#' @keywords internal
compute_order_events_table <- function(d) {

  checkmate::assert_data_frame(d[["df"]])
  checkmate::assert_list(d[["meta"]])

  hierarchy <- d[["meta"]][["hierarchy"]]
  group_vars <- d[["meta"]][["group_vars"]]
  event_group_var <- d[["meta"]][["event_group_var"]]

  results_df <- d[["df"]]

  hier_lvl_col <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
  count_col_prefix <- paste0(EC$VAL$SPECIAL_CHAR, "count")

  # Only keep rows with the total across all groups
  hierarchy_grid <- results_df |>
    dplyr::filter(dplyr::if_all(dplyr::all_of(c(group_vars, event_group_var)),
                                \(x) x %in% c(EC$VAL$TOTAL, EC$VAL$EVT_TOTAL))) |>
    dplyr::select(dplyr::all_of(c(hierarchy, hier_lvl_col, "n")))

  # Assign totals from each hierarchy level onto lower hierarchy levels
  for (hierarchy_level in seq_along(hierarchy)) {
    # Process all hierarchy levels up to this one
    hier_cols <- hierarchy[1:hierarchy_level]

    level_counts <- hierarchy_grid |>
      dplyr::filter(.data[[hier_lvl_col]] == hierarchy_level) |>
      dplyr::select(dplyr::all_of(c(hier_cols, "n"))) |>
      dplyr::rename(dplyr::all_of(stats::setNames("n", paste0(count_col_prefix, hierarchy_level))))

    hierarchy_grid <- hierarchy_grid |>
      dplyr::left_join(level_counts, by = hier_cols)
  }

  hierarchy_grid[["n"]] <- NULL

  # Convert NA to Inf as these summary levels should have the highest value for descending order
  hierarchy_grid <- hierarchy_grid |>
    dplyr::mutate(dplyr::across(dplyr::starts_with(count_col_prefix),
                                ~ replace(., is.na(.), Inf)))

  # Sort on descending counts and (when counts are the same) alphabetically on hierarchy values
  order_args <- list()
  for (hierarchy_level in seq_along(hierarchy)) {
    order_args <- c(order_args, list(-xtfrm(hierarchy_grid[[paste0(count_col_prefix, hierarchy_level)]]),
                                     as.character(hierarchy_grid[[hierarchy[hierarchy_level]]])))
  }
  hierarchy_grid <- hierarchy_grid[do.call(order, order_args), ]

  # Assign rank column with values from 1 to the number of rows
  hierarchy_grid[[paste0(EC$VAL$SPECIAL_CHAR, "rank")]] <- seq_len(nrow(hierarchy_grid))

  return(hierarchy_grid)
}

#' Converts the event table to wide format
#'
#' @param d `list`
#' A list returned from `compute_events_table()` containing the event data and metadata.
#'
#' @param min_percent `numeric`
#' The minimum percentage threshold for filtering events. Rows where the percentage of subjects is below this threshold
#' will have their cell values replaced with a dash instead of being shown.
#'
#' @param remove_rows_under_min_pct `logical(1)`
#' Whether to remove entire rows (across all groups) for which every group's percentage of subjects falls below
#' `min_percent`, instead of just replacing the cell values for those rows with a dash.
#'
#' @return A list containing:
#' - `df`: A wide-format data frame with the event counts and percentages for each group and hierarchy level.
#' - `meta`: A list of metadata related to the event table.
#'
#' @keywords internal
pivot_wide_format_events_table <- function(d, min_percent = 0, remove_rows_under_min_pct = FALSE) {
  checkmate::assert_data_frame(d[["df"]]) # DP
  checkmate::assert_list(d[["meta"]]) # DP

  hierarchy <- d[["meta"]][["hierarchy"]]
  group_vars <- d[["meta"]][["group_vars"]]
  event_group_var <- d[["meta"]][["event_group_var"]]
  total_vars <- d[["meta"]][["total_vars"]]
  table_type <- d[["meta"]][["table_type"]]
  df <- d[["df"]]

  # Flag when event group has been specified
  has_event_group <- !is.null(event_group_var) && length(event_group_var) > 0

  cell_col <- paste0(EC$VAL$SPECIAL_CHAR, "cell")

  # Remove unwanted total rows
  unwanted_total_vars <- setdiff(c(group_vars, event_group_var), total_vars)
  df <- dplyr::filter(df, dplyr::if_all(dplyr::all_of(unwanted_total_vars),
                                        \(x) !x %in% c(EC$VAL$TOTAL, EC$VAL$EVT_TOTAL)))

  pct_below_min <- df[["pct"]] < min_percent
  zero_count <- df[["n"]] == 0

  count <- ifelse(
    pct_below_min,
    "\u2014",
    ifelse(
      zero_count,
      "0",
      sprintf("%d ( %.2f %%)", df[["n"]], df[["pct"]])
    )
  )
  subjid <- purrr::map(df[["subjid"]], as.character)

  if (table_type == "time_at_risk") {
    time_at_risk <- ifelse(
      pct_below_min | is.na(df[["time_at_risk"]]),
      "\u2014",
      sprintf("%.2f", df[["time_at_risk"]])
    )
    incidence_rate <- ifelse(
      pct_below_min | is.na(df[["incidence_rate"]]),
      "\u2014",
      sprintf("%.2f", df[["incidence_rate"]])
    )

    cells <- list(
      count = count,
      subjid = subjid,
      time_at_risk = time_at_risk,
      incidence_rate = incidence_rate
    )

  } else {
    cells <- list(
      count = count,
      subjid = subjid
    )
  }

  df[[cell_col]] <- local({
    stopifnot(
      "cell components must all have length nrow(df)" = lengths(cells) ==
        nrow(df)
    )
    .mapply(list, cells, NULL) # NOTE(miguel): It would be nice if this generated character vectors instead of nested lists (see #ieghei)
  })

  if (remove_rows_under_min_pct) {
    pct_below_min_col <- paste0(EC$VAL$SPECIAL_CHAR, "pct_min_col")
    df[[pct_below_min_col]] <- pct_below_min
    df <- df |>
      dplyr::group_by(dplyr::across(dplyr::all_of(hierarchy))) |>
      dplyr::filter(!all(.data[[pct_below_min_col]])) |>
      dplyr::ungroup()
    df[[pct_below_min_col]] <- NULL
  }

  # Keep only the necessary columns
  df <- df[, c(hierarchy, group_vars, event_group_var, cell_col)]

  if (has_event_group) {
    # Combine event group cells across hierarchy and group variable values, as a list of lists,
    # each inner list named after an event group value.
    df <- df |>
      dplyr::group_by(dplyr::across(dplyr::all_of(c(hierarchy, group_vars)))) |>
      dplyr::summarise(!!cell_col := list(stats::setNames(.data[[cell_col]], .data[[event_group_var]])),
                       .groups = "drop")
  }

  # Ensure order reflects the final table display order
  df <- df[do.call(order, df[c(hierarchy, group_vars)]), ]

  wide_event <- tidyr::pivot_wider(
    df,
    id_cols = dplyr::all_of(hierarchy),
    names_from = dplyr::all_of(group_vars),
    names_sep = EC$VAL$SPECIAL_CHAR,
    values_from = dplyr::all_of(cell_col)
  )

  res <- list(
    df = wide_event,
    meta = c(
      d[["meta"]],
      list(min_percent = min_percent)
    )
  )

  res
}

#' Sorts the wide-format event table by the overall subject count ranking
#'
#' @param event_d `list`
#' A list returned from `pivot_wide_format_events_table()` containing the wide-format event data and metadata.
#'
#' @param sort_df `data.frame`
#' A data frame returned from `compute_order_events_table()` containing the sorted event data by subject counts.
#'
#' @return A list containing:
#' - `df`: A sorted wide-format data frame of event counts and percentages.
#' - `meta`: Metadata updated with the ranking information.
#'
#' @keywords internal
sort_wider_formatter_events_table <- function(event_d, sort_df) { # nolint
  checkmate::assert_data_frame(event_d[["df"]]) # DP
  checkmate::assert_list(event_d[["meta"]]) # DP
  checkmate::assert_data_frame(sort_df) # DP

  hierarchy <- event_d[["meta"]][["hierarchy"]]
  event_df <- event_d[["df"]]

  hier_lvl_col <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
  rank_col <- paste0(EC$VAL$SPECIAL_CHAR, "rank")

  sort_event_df <- sort_df[, c(hierarchy, hier_lvl_col, rank_col)] |>
    dplyr::inner_join(event_df, by = hierarchy)

  res <- list(
    df = sort_event_df,
    meta = c(event_d[["meta"]], list(rank_col = rank_col))
  )

  res
}

#' Renders the wide-format event table as an HTML table
#'
#' @param d `list`
#' A list returned from `sort_wider_formatter_events_table()` containing the sorted wide-format event data and metadata.
#'
#' @param var_labels `list`
#' A list of variable labels indexed by variable names.
#'
#' @param on_cell_click `character(0)`
#' A JavaScript callback function to be executed when a table cell is clicked. Default is `NULL`.
#'
#' @return An HTML table generated using `shiny::tags` and formatted for interactive display.
#'
#' @keywords internal
sort_wide_format_event_table_to_HTML <- function(collect_es, d, var_labels, on_cell_click = NULL) {
  checkmate::assert_data_frame(d[["df"]]) # DP
  checkmate::assert_list(d[["meta"]]) # DP

  hierarchy <- d[["meta"]][["hierarchy"]]
  group_vars <- d[["meta"]][["group_vars"]]
  pop_flag_vars <- d[["meta"]][["pop_flag_vars"]]
  event_group_var <- d[["meta"]][["event_group_var"]]
  event_group_vals <- d[["meta"]][["event_group_vals"]]
  worst_event_group <- d[["meta"]][["worst_event_group"]]
  total_group_val <- d[["meta"]][["total_group_val"]]
  denom_df <- d[["meta"]][["denom_df"]]
  table_type <- d[["meta"]][["table_type"]]
  min_percent <- d[["meta"]][["min_percent"]]
  any_event_text <- d[["meta"]][["any_event_text"]]
  df <- d[["df"]]

  # NOTE: `mod_hierarchical_count_table` is actually three different table kinds under a trench coat
  #       Look for references to `table_kind` to see how they differ.
  # TODO: Consider splitting the logic cleanly under the API layer
  table_kind <- "vanilla"
  if (length(event_group_vals) > 0) table_kind <- "event group"
  if (table_type == "time_at_risk") table_kind <- "time at risk"
  
  # IMPORTANT NOTE:
  # `collect_es(es_string)` assumes its argument is either:
  # - an HTML-safe _e_scaped _s_tring (if it is derived from app-creator-provided or data-dependent strings), or
  # - HTML/javascript strings provided by the module and checked during development.
  # Please, prefix escaped strings with `es_` to make correct use trivial to inpect.
  # See #es_example1 and #es_example2 below.
  # For more information, refer to https://www.joelonsoftware.com/2005/05/11/making-wrong-code-look-wrong/
  
  collect_es("<div>") # NOTE(#es_example1): This is an intentional HTML entity that we want to include as-is
  { # nolint
    collect_es("<p>")
    { # nolint
      es_title <- htmltools::htmlEscape({ # NOTE(#es_example2): Escaped because it includes the data-dependent `var_labels`
        mod_group_vars <- setdiff(group_vars, ".pop_group")
        title <- sprintf(
          "Event count by %s%s%s%s%s",
          paste(unlist(var_labels[hierarchy], use.names = FALSE), collapse = ", "),
          ifelse(length(mod_group_vars) == 0L, "",
                 paste("; group by", paste(unlist(var_labels[mod_group_vars], use.names = FALSE), collapse = ", "))),
          ifelse(length(pop_flag_vars) == 0L, "",
                 paste("; flag by", paste(unlist(var_labels[pop_flag_vars], use.names = FALSE), collapse = ", "))),
          ifelse(length(event_group_var) == 0L, "",
                 paste(paste0("; event group by",
                              ifelse(worst_event_group, " (worst)", "")),
                       paste(unlist(var_labels[event_group_var], use.names = FALSE), collapse = ", "))),
          ifelse(min_percent == 0, "",
                 sprintf("; minimum %.2f%%", min_percent))
        )
        
        title
      })
      collect_es(es_title)
    }
    collect_es("</p>")
    
    es_on_click_string_can_be_null <- sprintf(' onclick="%s"', on_cell_click)
    collect_es(paste0('<table class="table event-count"', es_on_click_string_can_be_null, "><tbody>"))
    { # nolint
      hier_lvl_col <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
      
      # header format strings
      thc_entry_fmt <- '<th class="text-center">%s</th>'
      thc_vertical_align_bottom_fmt <- '<th class="text-center" style="vertical-align: bottom;">%s</th>'
      thc_colspan_fmt <- '<th class="text-center short-border" colspan="%d">%s</th>'
      non_breaking_space <- "\u00A0"
      n_suffix_fmt <- paste0("(N", non_breaking_space, "=", non_breaking_space, "%s", ")")
      
      df_names <- names(df)
      internal_columns <- df_names[startsWith(df_names, EC$VAL$SPECIAL_CHAR)]
      data_columns <- df_names[!df_names %in% c(hierarchy, internal_columns)]
      es_data_columns <- htmltools::htmlEscape(data_columns)

      event_group_names <- names(df[[data_columns[[1]]]][[1]]) # assumes event groups repeat on all columns
      es_event_group_names <- htmltools::htmlEscape(event_group_names)

      # precompute constants that are independent from data
      es_total_group_val <- htmltools::htmlEscape(total_group_val)
      
      # render collapse icon once and paste it where necessary (see also: #manual_shiny_icon)
      es_active_collapse_control <- paste0(as.character(shiny::icon("table", onclick = "ec_collapse(this)")), " ")
      
      es_ec_val_special_char <- EC$VAL$SPECIAL_CHAR
      es_ec_val_total <- EC$VAL$TOTAL
      data_cell_fmt <- '<td column="%s">%s</td>' # TODO: Consider a numerical column id. Column labels repeat for each cell and can be long
      subcols_of_interest_mask <- local({
        res <- logical(0)
        if (nrow(df) && length(data_columns)) {
          all_columns <- names(df[[data_columns[[1]]]][[1]])
          res <- (all_columns != "subjid")
        }
        return(res)
      })

      es_time_at_risk_subheader_pieces <- c(
        "n (%)",
        paste0("Time", non_breaking_space, "at", non_breaking_space, "risk<br>(pt-yrs)"),
        "Rate/100<br>pt-yrs"
      )
      es_time_at_risk_subheader <- paste(sprintf(thc_vertical_align_bottom_fmt, es_time_at_risk_subheader_pieces), collapse = "")
      
      # Prepare denominator look-up
      n_denominator <- denom_df[[".N"]]
      names(n_denominator) <- denom_df[[".lookup"]]
      
      es_entry_header <- "<span></span>"
      
      es_split_data_columns <- strsplit(es_data_columns, split = es_ec_val_special_char, fixed = TRUE)
     
      n_subcols_per_col <- NULL
      calculated_colspan <- NULL
      if (table_kind == "time at risk") {
        n_subcols_per_col <- 3
        calculated_colspan <- 3
      } else if (table_kind == "event group") {
        n_subcols_per_col <- length(event_group_vals)
        calculated_colspan <- length(event_group_vals)
      } else { # table_kind is "vanilla"
        n_subcols_per_col <- 1
        calculated_colspan <- NULL
      }
      
      for (head_i in seq_along(group_vars)) {
        collect_es("<tr>")
        collect_es(sprintf(thc_entry_fmt, es_entry_header))
        
        if (head_i != length(group_vars)) {
          es_level_path <- character(length(es_split_data_columns))
          for (i in seq_along(es_split_data_columns)) {
            es_parts <- es_split_data_columns[[i]]
            es_level_path[[i]] <- paste(es_parts[1:head_i], collapse = es_ec_val_special_char)
          }
          
          es_rle_level_path <- rle(es_level_path)
          es_rle_values <- es_rle_level_path[["values"]]
          es_extracted_headers <- sub(paste0(".*", es_ec_val_special_char), "", es_rle_values)
          es_extracted_headers[es_extracted_headers == es_ec_val_total] <- es_total_group_val
          
          es_data_headers <- paste0("<span>", es_extracted_headers, "</span>")
          for (i in seq_along(es_data_headers)) {
            es_data_header <- es_data_headers[[i]]
            len <- es_rle_level_path[["lengths"]][[i]]
            es_col <- sprintf(thc_colspan_fmt, len * n_subcols_per_col, es_data_header)
            collect_es(es_col)
          }
        } else {
          es_extracted_headers <- sub(paste0(".*", es_ec_val_special_char), "", es_data_columns)
          es_extracted_headers[es_extracted_headers == es_ec_val_total] <- es_total_group_val
          
          n_suffixes <- sprintf(n_suffix_fmt, n_denominator[data_columns])
          es_data_headers <- vector("list", length = length(es_extracted_headers))
          for (i in seq_along(es_extracted_headers)) {
            es_data_headers[[i]] <- sprintf("<span>%s<br/>%s</span>", es_extracted_headers[[i]], n_suffixes[[i]])
          }
          
          for (i in seq_along(es_data_headers)) {
            es_col <- NULL
            if (is.null(calculated_colspan)) es_col <- sprintf(thc_vertical_align_bottom_fmt, es_data_headers[[i]])
            else es_col <- sprintf(thc_colspan_fmt, calculated_colspan, es_data_headers[[i]])
            collect_es(es_col)
          }
          
        }
        
        collect_es("</tr>")
      }
      
      # subheaders 
      if (table_kind == "time at risk") {
        collect_es("<tr>")
        collect_es(sprintf(thc_entry_fmt, "<span></span>"))
        collect_es(paste(rep(es_time_at_risk_subheader, length(data_columns)), collapse = ""))
        collect_es("</tr>")
      } else if (table_kind == "event group") {
        collect_es("<tr>")
        collect_es(sprintf(thc_entry_fmt, "<span></span>"))
        thc_vertical_align_bottom_span_fmt <- sprintf(thc_vertical_align_bottom_fmt, "<span>%s</span>")
        es_event_group_vals <- htmltools::htmlEscape(event_group_vals)
        es_header_for_one_col <- sprintf(thc_vertical_align_bottom_span_fmt, es_event_group_vals)
        es_header_for_all_cols <- paste(rep(es_header_for_one_col, length(data_columns)), collapse = "")
        collect_es(es_header_for_all_cols)
        collect_es("</tr>")
      } else { # table_kind is "vanilla"
        # no subheader
      }
      
      es_df_entry_name_col <- htmltools::htmlEscape({
        n_rows <- nrow(df)
        res <- vector("character", n_rows)
        for (i in 1:n_rows) {
          current_lvl_index <- df[[hier_lvl_col]][[i]]
          if (current_lvl_index == 0) {
            res[i] <- any_event_text # TODO: es_
          } else {
            curr_lvl_name <- hierarchy[[current_lvl_index]]
            res[i] <- as.character(df[[curr_lvl_name]][[i]])
          }
        }
        res
      })
      
      hierarchy_length <- length(hierarchy)
      
      # table body
      t0 <- Sys.time()
      for (r in seq_len(nrow(df))) {
        curr_hier_lvl <- df[[hier_lvl_col]][[r]]
        
        indent <- curr_hier_lvl
        es_data_cell_classes <- sprintf("indent-%d", indent)
        
        if (indent != 0L && curr_hier_lvl < hierarchy_length) {
          es_data_cell_classes <- paste(es_data_cell_classes, "bg-gray")
        }
        
        collect_es(sprintf('<tr row-id="%d" class="%s" indent="%d">', r, es_data_cell_classes, indent))
        { # nolint
          es_collapse_control <- ""
          if (curr_hier_lvl < hierarchy_length) es_collapse_control <- es_active_collapse_control

          es_entry_cell <- sprintf('<td><span class="truncate" title="%s">%s%s</span></td>',
                                   es_df_entry_name_col[[r]], es_collapse_control, es_df_entry_name_col[[r]])
          collect_es(es_entry_cell)

          if (table_kind == "time at risk") {
            # NOTE(miguel): The nested structure under df[[data_col]][[r]] slows us down.
            #               It's a list and it would be nice if it was a character vector instead, but the "subjid" column 
            #               (which we don't care about here) is a character vector and forces the container to be a list 
            #               (see #ieghei)
            for (data_col_idx in seq_along(data_columns)) {
              data_col <- data_columns[[data_col_idx]]
              es_data_col <- es_data_columns[[data_col_idx]]
              all_cols <- paste(sprintf(data_cell_fmt, es_data_col, df[[data_col]][[r]][subcols_of_interest_mask]),
                                collapse = "")
              collect_es(all_cols)
            }
          } else if (table_kind == "event group") {
            for (data_col_idx in seq_along(data_columns)) {
              data_col <- data_columns[[data_col_idx]]
              es_data_col <- es_data_columns[[data_col_idx]]
              event_group_list <- df[[data_col]][[r]]
              for (name_idx in seq_along(event_group_names)) {
                event_group_name <- event_group_names[[name_idx]]
                event_group <- event_group_list[[event_group_name]]
                es_event_group_name <- es_event_group_names[[name_idx]]
                # TODO: `es_column` is expensive to compute and balloons the size of the generated HTML. Use an integer col_id instead
                es_column <- paste0(es_data_col, es_ec_val_special_char, es_event_group_name) # Use special char as separator between column levels
                collect_es(sprintf(data_cell_fmt, es_column, event_group[["count"]]))
              }
            }
          } else { # table_kind is "vanilla"
            for (data_col_idx in seq_along(data_columns)) {
              data_col <- data_columns[[data_col_idx]]
              es_data_col <- es_data_columns[[data_col_idx]]
              col <- df[[data_col]][[r]]
              collect_es(sprintf(data_cell_fmt, es_data_col, col[["count"]]))
            }
          }
        }
        collect_es("</tr>")
      }
    } 
    collect_es("</tbody></table>")
  }
  collect_es("</div>")
  
  return(NULL)
}

#' Render HTML table into colector object
#'
#' @param collect_es `function`
#' Sink function for HTML substrings
#'
#' @param d `list`
#' A list returned from `sort_wider_formatter_events_table()` containing the sorted wide-format event data and metadata. # TODO: correct
#'
#' @param var_labels `list`
#' A list of variable labels indexed by variable names.
#'
#' @param on_cell_click `character(0)`
#' A JavaScript callback function to be executed when a table cell is clicked. Default is `NULL`.
#'
#' @keywords internal
HTML_from_table <- function(collect_es, d, var_labels, on_cell_click = NULL) {
  debug_msg("[sort_wide_format_event_table_to_HTML/in] %s", dim_txt(d[["df"]]))
  checkmate::assert_data_frame(d[["df"]]) # DP
  checkmate::assert_list(d[["meta"]]) # DP

  hierarchy <- d[["meta"]][["hierarchy"]]
  group_vars <- d[["meta"]][["group_vars"]]
  pop_flag_vars <- d[["meta"]][["pop_flag_vars"]]
  event_group_var <- d[["meta"]][["event_group_var"]]
  event_group_vals <- d[["meta"]][["event_group_vals"]]
  worst_event_group <- d[["meta"]][["worst_event_group"]]
  total_group_val <- d[["meta"]][["total_group_val"]]
  denom_df <- d[["meta"]][["denom_df"]]
  table_type <- d[["meta"]][["table_type"]]
  min_percent <- d[["meta"]][["min_percent"]]
  any_event_text <- d[["meta"]][["any_event_text"]]
  df <- d[["df"]]

  # NOTE: `mod_hierarchical_count_table` is actually three different table kinds under a trench coat
  #       Look for references to `table_kind` to see how they differ.
  # TODO: Consider splitting the logic cleanly under the API layer
  table_kind <- "vanilla"
  if (length(event_group_vals) > 0) table_kind <- "event group"
  if (table_type == "time_at_risk") table_kind <- "time at risk"
  
  # IMPORTANT NOTE:
  # `collect_es(es_string)` assumes its argument is either:
  # - an HTML-safe _e_scaped _s_tring (if it is derived from app-creator-provided or data-dependent strings), or
  # - HTML/javascript strings provided by the module and checked during development.
  # Please, prefix escaped strings with `es_` to make correct use trivial to inpect.
  # See #es_example1 and #es_example2 below.
  # For more information, refer to https://www.joelonsoftware.com/2005/05/11/making-wrong-code-look-wrong/
  
  collect_es("<div>") # NOTE(#es_example1): This is an intentional HTML entity that we want to include as-is
  { # nolint
    collect_es("<p>")
    { # nolint
      es_title <- htmltools::htmlEscape({ # NOTE(#es_example2): Escaped because it includes the data-dependent `var_labels`
        mod_group_vars <- setdiff(group_vars, ".pop_group")
        title <- sprintf(
          "Event count by %s%s%s%s%s",
          paste(unlist(var_labels[hierarchy], use.names = FALSE), collapse = ", "),
          ifelse(length(mod_group_vars) == 0L, "",
                 paste("; group by", paste(unlist(var_labels[mod_group_vars], use.names = FALSE), collapse = ", "))),
          ifelse(length(pop_flag_vars) == 0L, "",
                 paste("; flag by", paste(unlist(var_labels[pop_flag_vars], use.names = FALSE), collapse = ", "))),
          ifelse(length(event_group_var) == 0L, "",
                 paste(paste0("; event group by",
                              ifelse(worst_event_group, " (worst)", "")),
                       paste(unlist(var_labels[event_group_var], use.names = FALSE), collapse = ", "))),
          ifelse(min_percent == 0, "",
                 sprintf("; minimum %.2f%%", min_percent))
        )
        
        title
      })
      collect_es(es_title)
    }
    collect_es("</p>")
    
    es_on_click_string_can_be_null <- sprintf(' onclick="%s"', on_cell_click)
    collect_es(paste0('<table class="table event-count"', es_on_click_string_can_be_null, "><tbody>"))
    { # nolint
      hier_lvl_col <- paste0(EC$VAL$SPECIAL_CHAR, "lvl")
      
      # header format strings
      thc_entry_fmt <- '<th class="text-center">%s</th>'
      thc_vertical_align_bottom_fmt <- '<th class="text-center" style="vertical-align: bottom;">%s</th>'
      thc_colspan_fmt <- '<th class="text-center short-border" colspan="%d">%s</th>'
      non_breaking_space <- "\u00A0"
      n_suffix_fmt <- paste0("(N", non_breaking_space, "=", non_breaking_space, "%s", ")")
      
      df_names <- names(df)
      internal_columns <- df_names[startsWith(df_names, EC$VAL$SPECIAL_CHAR)]
      data_columns <- df_names[!df_names %in% c(hierarchy, internal_columns)]
      es_data_columns <- htmltools::htmlEscape(data_columns)

      event_group_names <- names(df[[data_columns[[1]]]][[1]]) # assumes event groups repeat on all columns
      es_event_group_names <- htmltools::htmlEscape(event_group_names)

      # precompute constants that are independent from data
      es_total_group_val <- htmltools::htmlEscape(total_group_val)
      
      # render collapse icon once and paste it where necessary (see also: #manual_shiny_icon)
      es_active_collapse_control <- paste0(as.character(shiny::icon("table", onclick = "ec_collapse(this)")), " ")
      
      es_ec_val_special_char <- EC$VAL$SPECIAL_CHAR
      es_ec_val_total <- EC$VAL$TOTAL
      data_cell_fmt <- '<td column="%s">%s</td>' # TODO: Consider a numerical column id. Column labels repeat for each cell and can be long
      subcols_of_interest_mask <- local({
        res <- logical(0)
        if (nrow(df) && length(data_columns)) {
          all_columns <- names(df[[data_columns[[1]]]][[1]])
          res <- (all_columns != "subjid")
        }
        return(res)
      })

      es_time_at_risk_subheader_pieces <- c(
        "n (%)",
        paste0("Time", non_breaking_space, "at", non_breaking_space, "risk<br>(pt-yrs)"),
        "Rate/100<br>pt-yrs"
      )
      es_time_at_risk_subheader <- paste(sprintf(thc_vertical_align_bottom_fmt, es_time_at_risk_subheader_pieces), collapse = "")
      
      # Prepare denominator look-up
      n_denominator <- denom_df[[".N"]]
      names(n_denominator) <- denom_df[[".lookup"]]
      
      es_entry_header <- "<span></span>"
      
      es_split_data_columns <- strsplit(es_data_columns, split = es_ec_val_special_char, fixed = TRUE)
     
      n_subcols_per_col <- NULL
      calculated_colspan <- NULL
      if (table_kind == "time at risk") {
        n_subcols_per_col <- 3
        calculated_colspan <- 3
      } else if (table_kind == "event group") {
        n_subcols_per_col <- length(event_group_vals)
        calculated_colspan <- length(event_group_vals)
      } else { # table_kind is "vanilla"
        n_subcols_per_col <- 1
        calculated_colspan <- NULL
      }
      
      for (head_i in seq_along(group_vars)) {
        collect_es("<tr>")
        collect_es(sprintf(thc_entry_fmt, es_entry_header))
        
        if (head_i != length(group_vars)) {
          es_level_path <- character(length(es_split_data_columns))
          for (i in seq_along(es_split_data_columns)) {
            es_parts <- es_split_data_columns[[i]]
            es_level_path[[i]] <- paste(es_parts[1:head_i], collapse = es_ec_val_special_char)
          }
          
          es_rle_level_path <- rle(es_level_path)
          es_rle_values <- es_rle_level_path[["values"]]
          es_extracted_headers <- sub(paste0(".*", es_ec_val_special_char), "", es_rle_values)
          es_extracted_headers[es_extracted_headers == es_ec_val_total] <- es_total_group_val
          
          es_data_headers <- paste0("<span>", es_extracted_headers, "</span>")
          for (i in seq_along(es_data_headers)) {
            es_data_header <- es_data_headers[[i]]
            len <- es_rle_level_path[["lengths"]][[i]]
            es_col <- sprintf(thc_colspan_fmt, len * n_subcols_per_col, es_data_header)
            collect_es(es_col)
          }
        } else {
          es_extracted_headers <- sub(paste0(".*", es_ec_val_special_char), "", es_data_columns)
          es_extracted_headers[es_extracted_headers == es_ec_val_total] <- es_total_group_val
          
          n_suffixes <- sprintf(n_suffix_fmt, n_denominator[data_columns])
          es_data_headers <- vector("list", length = length(es_extracted_headers))
          for (i in seq_along(es_extracted_headers)) {
            es_data_headers[[i]] <- sprintf("<span>%s<br/>%s</span>", es_extracted_headers[[i]], n_suffixes[[i]])
          }
          
          for (i in seq_along(es_data_headers)) {
            es_col <- NULL
            if (is.null(calculated_colspan)) es_col <- sprintf(thc_vertical_align_bottom_fmt, es_data_headers[[i]])
            else es_col <- sprintf(thc_colspan_fmt, calculated_colspan, es_data_headers[[i]])
            collect_es(es_col)
          }
          
        }
        
        collect_es("</tr>")
      }
      
      # subheaders 
      if (table_kind == "time at risk") {
        collect_es("<tr>")
        collect_es(sprintf(thc_entry_fmt, "<span></span>"))
        collect_es(paste(rep(es_time_at_risk_subheader, length(data_columns)), collapse = ""))
        collect_es("</tr>")
      } else if (table_kind == "event group") {
        collect_es("<tr>")
        collect_es(sprintf(thc_entry_fmt, "<span></span>"))
        thc_vertical_align_bottom_span_fmt <- sprintf(thc_vertical_align_bottom_fmt, "<span>%s</span>")
        es_event_group_vals <- htmltools::htmlEscape(event_group_vals)
        es_header_for_one_col <- sprintf(thc_vertical_align_bottom_span_fmt, es_event_group_vals)
        es_header_for_all_cols <- paste(rep(es_header_for_one_col, length(data_columns)), collapse = "")
        collect_es(es_header_for_all_cols)
        collect_es("</tr>")
      } else { # table_kind is "vanilla"
        # no subheader
      }
      
      es_df_entry_name_col <- htmltools::htmlEscape({
        n_rows <- nrow(df)
        res <- vector("character", n_rows)
        for (i in 1:n_rows) {
          current_lvl_index <- df[[hier_lvl_col]][[i]]
          if (current_lvl_index == 0) {
            res[i] <- any_event_text # TODO: es_
          } else {
            curr_lvl_name <- hierarchy[[current_lvl_index]]
            res[i] <- as.character(df[[curr_lvl_name]][[i]])
          }
        }
        res
      })
      
      hierarchy_length <- length(hierarchy)
      
      # table body
      t0 <- Sys.time()
      for (r in seq_len(nrow(df))) {
        curr_hier_lvl <- df[[hier_lvl_col]][[r]]
        
        indent <- curr_hier_lvl
        es_data_cell_classes <- sprintf("indent-%d", indent)
        
        if (indent != 0L && curr_hier_lvl < hierarchy_length) {
          es_data_cell_classes <- paste(es_data_cell_classes, "bg-gray")
        }
        
        collect_es(sprintf('<tr row-id="%d" class="%s" indent="%d">', r, es_data_cell_classes, indent))
        { # nolint
          es_collapse_control <- ""
          if (curr_hier_lvl < hierarchy_length) es_collapse_control <- es_active_collapse_control

          es_entry_cell <- sprintf('<td><span class="truncate" title="%s">%s%s</span></td>',
                                   es_df_entry_name_col[[r]], es_collapse_control, es_df_entry_name_col[[r]])
          collect_es(es_entry_cell)

          if (table_kind == "time at risk") {
            # NOTE(miguel): The nested structure under df[[data_col]][[r]] slows us down.
            #               It's a list and it would be nice if it was a character vector instead, but the "subjid" column 
            #               (which we don't care about here) is a character vector and forces the container to be a list 
            #               (see #ieghei)
            for (data_col_idx in seq_along(data_columns)) {
              data_col <- data_columns[[data_col_idx]]
              es_data_col <- es_data_columns[[data_col_idx]]
              all_cols <- paste(sprintf(data_cell_fmt, es_data_col, df[[data_col]][[r]][subcols_of_interest_mask]),
                                collapse = "")
              collect_es(all_cols)
            }
          } else if (table_kind == "event group") {
            for (data_col_idx in seq_along(data_columns)) {
              data_col <- data_columns[[data_col_idx]]
              es_data_col <- es_data_columns[[data_col_idx]]
              event_group_list <- df[[data_col]][[r]]
              for (name_idx in seq_along(event_group_names)) {
                event_group_name <- event_group_names[[name_idx]]
                event_group <- event_group_list[[event_group_name]]
                es_event_group_name <- es_event_group_names[[name_idx]]
                # TODO: `es_column` is expensive to compute and balloons the size of the generated HTML. Use an integer col_id instead
                es_column <- paste0(es_data_col, es_ec_val_special_char, es_event_group_name) # Use special char as separator between column levels
                collect_es(sprintf(data_cell_fmt, es_column, event_group[["count"]]))
              }
            }
          } else { # table_kind is "vanilla"
            for (data_col_idx in seq_along(data_columns)) {
              data_col <- data_columns[[data_col_idx]]
              es_data_col <- es_data_columns[[data_col_idx]]
              col <- df[[data_col]][[r]]
              collect_es(sprintf(data_cell_fmt, es_data_col, col[["count"]]))
            }
          }
        }
        collect_es("</tr>")
      }
    } 
    collect_es("</tbody></table>")
  }
  collect_es("</div>")
  
  return(NULL)
}

#' Derive SMQ and UDAEC hierarchy variables
#'
#' @param base_data `data.frame`
#' Event data used to derive the hierarchy variables.
#'
#' @param smq_vars `character(1+)`
#' Names of the source columns containing SMQ indicators or categories.
#'
#' @param smq_name `character(1)`
#' Name of the derived SMQ variable.
#'
#' @param smq_na_label `character(1)`
#' Label used for the derived SMQ variable when the source values are missing/`NA`.
#'
#' @param udaec_name `character(1)`
#' Name of the derived UDAEC variable.
#'
#' @param udaec_list `list|NULL`
#' Optional named list defining UDAEC categories.
#'
#' @param udaec_na_label `character(1)`
#' Label used for the derived UDAEC variable when no category applies (i.e., the subject
#' does not match any of the categories defined in `udaec_list`).
#'
#' @return A data frame containing the derived hierarchy variables.
#'
#' @keywords internal
derive_smq_dataset <- function(base_data,
                               smq_vars,
                               smq_name,
                               smq_na_label,
                               udaec_name,
                               udaec_list = NULL,
                               udaec_na_label) {

  checkmate::assert_character(smq_vars, unique = TRUE)
  checkmate::assert_subset(smq_vars, names(base_data))
  checkmate::assert_character(smq_name, min.chars = 1)
  checkmate::assert_character(udaec_name, min.chars = 1)
  checkmate::assert_list(udaec_list, types = "list", null.ok = TRUE, unique = TRUE)

  smq_name_var <- paste0(smq_name, "_name")
  lbls <- get_lbls(base_data)
  base_data_join <- dplyr::select(base_data, -dplyr::all_of(smq_vars))

  d <- base_data |>
    tidyr::pivot_longer(
      dplyr::all_of(smq_vars),
      names_to = smq_name_var,
      values_to = smq_name
    ) |>
    dplyr::mutate(!!smq_name_var := factor(.data[[smq_name_var]])) |>
    dplyr::filter(.data[[smq_name]] != "") |>
    dplyr::right_join(base_data_join, by = names(base_data_join)) |>
    dplyr::mutate(!!smq_name := factor(dplyr::if_else(is.na(.data[[smq_name]]), smq_na_label, .data[[smq_name]])))

  if (!is.null(udaec_list)) {
    udaec_lookup <- dplyr::bind_rows(
      lapply(names(udaec_list), function(udaec) {

        smq_sources <- udaec_list[[udaec]][["smq_vars"]]
        if (is.null(smq_sources) || length(smq_sources) == 0) {
          return(NULL)
        }

        data.frame(
          .smq_source = smq_sources, # starts with . to avoid potential name collision with smq_name
          .udaec = udaec, # starts with . to avoid potential name collision with udaec_name
          stringsAsFactors = FALSE
        )
      })
    )

    if (nrow(udaec_lookup) == 0 || !".smq_source" %in% names(udaec_lookup)) {
      d[[udaec_name]] <- factor("", levels = c(names(udaec_list), smq_na_label))
      d <- dplyr::select(d, -dplyr::all_of(smq_name_var))
    } else {
      d <- d |>
        dplyr::mutate(.smq_source = as.character(.data[[smq_name_var]])) |>
        dplyr::left_join(udaec_lookup, by = ".smq_source") |>
        dplyr::mutate(
          !!udaec_name := factor(
            dplyr::if_else(is.na(.data[[".udaec"]]), udaec_na_label, .data[[".udaec"]]),
            levels = c(names(udaec_list), udaec_na_label)
          )
        ) |>
        dplyr::select(-dplyr::all_of(c(smq_name_var, ".smq_source", ".udaec")))
    }

    pt_rows <- dplyr::bind_rows(
      lapply(names(udaec_list), function(udaec) {
        udaec_definition <- udaec_list[[udaec]]
        pt_var <- udaec_definition[["pt_var"]]
        pt_values <- udaec_definition[["pt_values"]]

        if (is.null(pt_var) || is.null(pt_values)) {
          return(NULL)
        }

        base_data |>
          dplyr::filter(.data[[pt_var]] %in% pt_values) |>
          dplyr::select(-dplyr::all_of(smq_vars)) |>
          dplyr::mutate(
            !!smq_name := smq_na_label,
            !!udaec_name := udaec
          )
      })
    )

    d <- dplyr::bind_rows(d, pt_rows) |>
      dplyr::mutate(
        !!smq_name := factor(.data[[smq_name]]),
        !!udaec_name := factor(
          dplyr::if_else(is.na(.data[[udaec_name]]), udaec_na_label, as.character(.data[[udaec_name]])),
          levels = c(names(udaec_list), udaec_na_label)
        )
      ) |>
      dplyr::distinct()
  } else {
    d <- d |>
      dplyr::select(-dplyr::all_of(smq_name_var))
  }

  d <- set_lbls(d, lbls[!names(lbls) %in% smq_vars])

  return(d)
}



#' UI for the event count module
#'
#' @inheritParams mod_hierarchical_count_table
#' @inheritParams hierarchical_count_table_server
#'
#' @param enable_smq `[logical(1)]`
#'
#' A flag to indicate whether to display the SMQ/UDAEC category filter UI.
#' This should be enabled when the server is configured with `smq_vars` and
#' `smq_name`.
#'
#' @return A `shiny::div` containing the user interface for selecting hierarchy, group,
#' and minimum percentage for event counting.
#'
#' @keywords main
#'
#' @export
hierarchical_count_table_ui <- function(id,
                                        show_pop_flag_selection = FALSE,
                                        show_event_group_by = FALSE,
                                        show_time_at_risk_options = FALSE,
                                        default_pop_flags_after_groups = FALSE,
                                        default_total = TRUE,
                                        default_risk = FALSE,
                                        default_min_percent = 0,
                                        default_remove_rows_under_min_percent = FALSE,
                                        enable_smq = FALSE) {

  ns <- shiny::NS(id)

  # Initialize optional selections
  pop_flags <- NULL
  event_by_group <- NULL
  time_at_risk_options <- NULL

  if (show_pop_flag_selection) {
    pop_flags <- shiny::div(
      shiny::tags$hr(),
      col_menu_UI(id = ns(EC$ID$POP_FLAG_VARS)),
      shiny::checkboxInput(ns(EC$ID$POP_FLAGS_AFTER_GROUPS),
                           label = EC$LBL$POP_FLAGS_AFTER_GROUPS,
                           value = default_pop_flags_after_groups)
    )
  }

  if (show_event_group_by) {
    event_by_group <- shiny::div(
      shiny::tags$hr(),
      col_menu_UI(id = ns(EC$ID$EVENT_GROUP))
    )
  } else if (show_time_at_risk_options) {
    time_at_risk_options <- shiny::div(
      shiny::tags$hr(),
      col_menu_UI(id = ns(EC$ID$EVENT_DATE)),
      col_menu_UI(id = ns(EC$ID$ORIGIN_DATE)),
      col_menu_UI(id = ns(EC$ID$CENSOR_DATE)),
      shiny::tags$hr(),
      shiny::checkboxInput(ns(EC$ID$RISK_FLAG),
                           label = shiny::span(EC$LBL$RISK_FLAG,
                                               shiny::icon("circle-info",
                                                           title = EC$INFO$RISK_FLAG)),
                           value = default_risk)
    )
  }

  smqs <- NULL
  if (enable_smq) {
    smqs <- shiny::uiOutput(ns(EC$ID$SMQ_UI))
  }

  drop_menu <- shinyWidgets::dropMenu(
    shiny::tags[["button"]](
      id = ns(EC$ID$DROP_MENU),
      EC$LBL$DROP_MENU,
      class = "btn btn-default"
    ),
    col_menu_UI(id = ns(EC$ID$HIERARCHY)),
    col_menu_UI(id = ns(EC$ID$GRP)),
    pop_flags,
    shiny::tags$hr(),
    shiny::numericInput(
      ns(EC$ID$MIN_PERCENT),
      label = EC$LBL$MIN_PERCENT,
      value = default_min_percent,
      min = 0,
      max = 100
    ),
    shiny::checkboxInput(
      ns(EC$ID$REMOVE_ROWS_UNDER_MIN_PERCENT),
      label = EC$LBL$REMOVE_ROWS_UNDER_MIN_PERCENT,
      value = default_remove_rows_under_min_percent
    ),
    shiny::checkboxInput(
      ns(EC$ID$TOTAL_FLAG),
      label = EC$LBL$TOTAL_FLAG,
      value = default_total
    ),
    event_by_group,
    smqs,
    time_at_risk_options,
    options = shinyWidgets::dropMenuOptions(
      popperOptions = list(
        modifiers = list(
          preventOverflow = list(
            enabled = TRUE,
            boundariesElement = "scrollParent",
            priority = list("left", "right", "bottom", "top")
          )
        )
      )
    ),
    style = "max-height: 85vh; overflow-y: auto; overflow-x: hidden; padding: 10px;"
  )

  shiny::div(
    class = "hier_count_table",
    shiny::tagList(
      shiny::div(style = "display: inline-block;",
                 drop_menu),
      shiny::div(style = "display: inline-block;",
                 mod_export_counttable_UI(ns(EC$ID$TAB_DOWNLOAD)))
    ),
    shiny::uiOutput(ns(EC$ID$TABLE))
  )
}

compute_events_table_original <- function(
  event_df, pop_df, hierarchy, group_vars, subjid_var, pop_flag_vars, event_group_var,
  worst_event_group_vars, origin_date_var, censor_date_var, event_date_var, total,
  total_group_val, event_group_total_val, compute_risk, any_event_text, min_percent,
  remove_rows_under_min_percent
  ) {
  # NOTE: This function is a collection of calls to four other well-documented functions.
  #       It serves two purposes:
  #       - Temporary reference implementation for the on-going effort to reduce the time it takes to 
  #         generate the final table.
  #       - Actual implementation for the `table_kind`s still not covered through a faster path

  events_table_raw <- compute_events_table(event_df = event_df,
                                           pop_df = pop_df,
                                           hierarchy = hierarchy,
                                           group_vars = group_vars,
                                           subjid_var = subjid_var,
                                           pop_flag_vars = pop_flag_vars,
                                           event_group_var = event_group_var,
                                           worst_event_group_vars = worst_event_group_vars,
                                           origin_date_var = origin_date_var,
                                           censor_date_var = censor_date_var,
                                           event_date_var = event_date_var,
                                           total = total,
                                           total_group_val = total_group_val,
                                           event_group_total_val = event_group_total_val,
                                           compute_risk = compute_risk,
                                           any_event_text = any_event_text)
  # Show warning when origin date is after non-missing censor date (bad data!)
  shiny::validate(
    shiny::need(
      is.null(events_table_raw$meta$warning_message),
      events_table_raw$meta$warning_message
    )
  )
  
  sorted_events_table <- compute_order_events_table(events_table_raw)
  
  t <- pivot_wide_format_events_table(
    events_table_raw,
    min_percent,
    remove_rows_under_min_percent
  )
  
  t <- sort_wider_formatter_events_table(t, sorted_events_table)
  
  return(t)
}

#' Server logic for the event count module
#'
#' @param id `[character(0)]`
#'
#' The ID for the event count module instance.
#'
#' @param table_dataset `[data.frame]`
#'
#' A reactive dataset containing the event data.
#'
#' @param pop_dataset `[data.frame]`
#'
#' A reactive dataset containing the population data.
#'
#' @param on_sbj_click_fun `[function]`
#'
#' Function to invoke when a participant identifier is clicked.
#'
#' @inheritParams mod_hierarchical_count_table
#'
#' @return A reactive value containing the list of participant identifiers in the clicked cell, if applicable.
#'
#' @keywords main
#'
#' @export
#'
hierarchical_count_table_server <- function(
    id,
    table_dataset,
    pop_dataset,
    subjid_var,
    show_pop_flag_selection = FALSE,
    show_event_group_by = FALSE,
    show_time_at_risk_options = FALSE,
    show_modal_on_click = TRUE,
    on_sbj_click_fun = function() NULL,
    default_hierarchy = NULL,
    hierarchy_choices = NULL,
    default_group = NULL,
    group_choices = NULL,

    default_pop_flags = NULL,
    pop_flag_choices = NULL,

    default_event_group = NULL,
    event_group_choices = NULL,
    event_group_totals = NULL,
    worst_event_group_vars = NULL,

    default_event_date = NULL,
    event_date_choices = NULL,
    default_origin_date = NULL,
    origin_date_choices = NULL,
    default_censor_date = NULL,
    censor_date_choices = NULL,

    smq_name = NULL,
    smq_vars = NULL,
    smq_na_label = "Other",
    udaec_name = NULL,
    udaec_list = NULL,
    udaec_na_label = "Other",

    any_event_text = "Participants with any event",
    intended_use_label = NULL
) {

  mod <- function(input, output, session) {
    ns <- session[["ns"]]

    inputs <- list()

    enable_smq <- if (!is.null(smq_vars) && !is.null(smq_name)) TRUE else FALSE

    if (enable_smq) {

      table_dataset_smq <- shiny::reactive({
        base_data <- table_dataset()

       derive_smq_dataset(
          base_data = base_data,
          smq_vars = smq_vars,
          smq_name = smq_name,
          smq_na_label = smq_na_label,
          udaec_name = udaec_name,
          udaec_list = udaec_list,
          udaec_na_label = udaec_na_label
        )
      })

      if (!is.null(hierarchy_choices)) hierarchy_choices <- c(hierarchy_choices, smq_name, udaec_name)

      inputs[[EC$ID$HIERARCHY]] <- col_menu_server(
        id = EC$ID$HIERARCHY, data = table_dataset_smq,
        label = shiny::span(EC$LBL$HIERARCHY,
                            shiny::icon("circle-info",
                                        title = EC$INFO$HIERARCHY)),
        include_func = function(var, var_name) {
          (is.factor(var) || is.character(var)) &&
            var_name != subjid_var &&
            (is.null(hierarchy_choices) || var_name %in% hierarchy_choices)
        },
        default = default_hierarchy,
        multiple = TRUE,
        include_none = FALSE,
        options = list(maxItems = EC$CONST$MAX_HIERARCHY, plugins = list("drag_drop"))
      )

      output[[EC$ID$SMQ_UI]] <- shiny::renderUI({

        input_hierarchy <- inputs[[EC$ID$HIERARCHY]]()

        if (!is.null(input_hierarchy) && (smq_name %in% input_hierarchy | udaec_name %in% input_hierarchy)) {
          if (udaec_name %in% input_hierarchy) {
            choices <- unique(table_dataset_smq()[[udaec_name]])
            label <- paste(udaec_name, "categories:")
          } else {
            choices <- unique(table_dataset_smq()[[smq_name]])
            label <- paste(smq_name, "categories:")
          }
          smq_input <- shiny::isolate(input[[EC$ID$SMQ]])

          if (!is.null(smq_input) && all(smq_input %in% choices)) {
            selected <- smq_input
          } else {
            selected <- utils::head(choices, 1)
          }

          shiny::div(
            id = ns(EC$ID$SMQ_DIV),
            shiny::tags$hr(),

            shiny::tagList(
              shiny::tags$style(
                shiny::HTML(sprintf("
                #%s .vscomp-option.selected .checkbox-icon::after,
                #%s .vscomp-toggle-all-checkbox.checked::after {
                border-color: #08312A !important;
                border-left-color: transparent !important;
                border-top-color: transparent !important;
                }
                ", ns(EC$ID$SMQ_DIV), ns(EC$ID$SMQ_DIV)))
              ),
              shinyWidgets::virtualSelectInput(
                inputId = ns(EC$ID$SMQ),
                label = label,
                choices = choices,
                multiple = TRUE,
                selected = selected,
                showValueAsTags = TRUE,
                showSelectedOptionsFirst = TRUE,
                search = TRUE
              )
            )

          )
        }

      })

      shiny::outputOptions(output, EC$ID$SMQ_UI, suspendWhenHidden = FALSE)

      filtered_table_dataset_smq <- shiny::reactive({
        if (udaec_name %in% inputs[[EC$ID$HIERARCHY]]()) {
          table_dataset_smq() |>
            dplyr::filter(get(udaec_name) %in% input[[EC$ID$SMQ]])
        } else if (smq_name %in% inputs[[EC$ID$HIERARCHY]]()) {
          table_dataset_smq() |>
            dplyr::filter(get(smq_name) %in% input[[EC$ID$SMQ]])
        } else {
          table_dataset_smq()
        }
      })

    } else {
      inputs[[EC$ID$HIERARCHY]] <- col_menu_server(
        id = EC$ID$HIERARCHY, data = table_dataset,
        label = shiny::span(EC$LBL$HIERARCHY,
                            shiny::icon("circle-info",
                                        title = EC$INFO$HIERARCHY)),
        include_func = function(var, var_name) {
          (is.factor(var) || is.character(var)) &&
            var_name != subjid_var &&
            (is.null(hierarchy_choices) || var_name %in% hierarchy_choices)
        },
        default = default_hierarchy,
        multiple = TRUE,
        include_none = FALSE,
        options = list(maxItems = EC$CONST$MAX_HIERARCHY, plugins = list("drag_drop"))
      )
    }

    inputs[[EC$ID$GRP]] <- col_menu_server(
      id = EC$ID$GRP, data = pop_dataset,
      label = shiny::span(EC$LBL$GRP,
                          shiny::icon("circle-info",
                                      title = EC$INFO$GRP)),
      include_func = function(var, var_name) {
        (is.factor(var) || is.character(var)) &&
          var_name != subjid_var &&
          (is.null(group_choices) || var_name %in% group_choices)
      },
      default = default_group,
      multiple = TRUE,
      include_none = FALSE,
      options = list(maxItems = 2, plugins = list("drag_drop"))
    )

    inputs[[EC$ID$MIN_PERCENT]] <- shiny::reactive({
      input[[EC$ID$MIN_PERCENT]]
    })

    inputs[[EC$ID$REMOVE_ROWS_UNDER_MIN_PERCENT]] <- shiny::reactive({
      input[[EC$ID$REMOVE_ROWS_UNDER_MIN_PERCENT]]
    })

    inputs[[EC$ID$TOTAL_FLAG]] <- shiny::reactive({
      input[[EC$ID$TOTAL_FLAG]]
    })

    if (show_pop_flag_selection) {
      inputs[[EC$ID$POP_FLAG_VARS]] <- col_menu_server(
        id = EC$ID$POP_FLAG_VARS,
        data = pop_dataset,
        label = EC$LBL$POP_FLAG_VARS,
        include_func = function(var, var_name) {
          (is.factor(var) || is.character(var)) &&
            var_name != subjid_var &&
            ((is.null(pop_flag_choices) && grepl("FL([0-9]*)?$", var_name)) || var_name %in% pop_flag_choices)
        },
        default = default_pop_flags,
        multiple = TRUE,
        include_none = FALSE,
        options = list(plugins = list("drag_drop"))
      )

      inputs[[EC$ID$POP_FLAGS_AFTER_GROUPS]] <- shiny::reactive(input[[EC$ID$POP_FLAGS_AFTER_GROUPS]])
    }

    if (show_event_group_by) {
      inputs[[EC$ID$EVENT_GROUP]] <- col_menu_server(
        id = EC$ID$EVENT_GROUP, data = table_dataset,
        label = shiny::span(EC$LBL$EVENT_GROUP,
                            shiny::icon("circle-info",
                                        title = EC$INFO$EVENT_GROUP)),
        include_func = function(var, var_name) {
          (is.factor(var) || is.character(var)) &&
            var_name != subjid_var &&
            (is.null(event_group_choices) || var_name %in% event_group_choices)
        },
        default = default_event_group,
        include_none = FALSE
      )
    } else if (show_time_at_risk_options) {
      inputs[[EC$ID$EVENT_DATE]] <- col_menu_server(
        id = EC$ID$EVENT_DATE, data = table_dataset,
        label = shiny::uiOutput(ns(EC$ID$EVENT_DATE_LBL)),
        include_func = function(var, var_name) {
          inherits(var, "Date") &&
            (is.null(event_date_choices) || var_name %in% event_date_choices)
        },
        default = default_event_date,
        include_none = FALSE
      )

      inputs[[EC$ID$ORIGIN_DATE]] <- col_menu_server(
        id = EC$ID$ORIGIN_DATE, data = pop_dataset,
        label = shiny::uiOutput(ns(EC$ID$ORIGIN_DATE_LBL)),
        include_func = function(var, var_name) {
          inherits(var, "Date") &&
            (is.null(origin_date_choices) || var_name %in% origin_date_choices)
        },
        default = default_origin_date,
        include_none = FALSE
      )

      inputs[[EC$ID$CENSOR_DATE]] <- col_menu_server(
        id = EC$ID$CENSOR_DATE, data = pop_dataset,
        label = shiny::uiOutput(ns(EC$ID$CENSOR_DATE_LBL)),
        include_func = function(var, var_name) {
          inherits(var, "Date") &&
            (is.null(censor_date_choices) || var_name %in% censor_date_choices)
        },
        default = default_censor_date,
        include_none = FALSE
      )

      # Build span label for date column input with warning and info icons
      date_label_span <- function(flag, date, label_text, label_info) {
        date_empty <- is.null(date) || length(date) == 0

        shiny::span(
          if (isTRUE(flag) && date_empty) {
            shiny::icon("triangle-exclamation",
                        title = EC$WARN$REQ_TIME_AT_RISK,
                        style = "color: orange; margin-right: 5px;")
          },
          label_text,
          shiny::icon("circle-info",
                      title = label_info)
        )
      }

      # Apply event date span label
      output[[EC$ID$EVENT_DATE_LBL]] <- shiny::renderUI({
        date_label_span(flag = input[[EC$ID$RISK_FLAG]],
                        date = inputs[[EC$ID$EVENT_DATE]](),
                        label_text = EC$LBL$EVENT_DATE,
                        label_info = EC$INFO$EVENT_DATE)
      })

      # Apply origin date span label
      output[[EC$ID$ORIGIN_DATE_LBL]] <- shiny::renderUI({
        date_label_span(flag = input[[EC$ID$RISK_FLAG]],
                        date = inputs[[EC$ID$ORIGIN_DATE]](),
                        label_text = EC$LBL$ORIGIN_DATE,
                        label_info = EC$INFO$ORIGIN_DATE)
      })

      # Apply censor date span label
      output[[EC$ID$CENSOR_DATE_LBL]] <- shiny::renderUI({
        date_label_span(flag = input[[EC$ID$RISK_FLAG]],
                        date = inputs[[EC$ID$CENSOR_DATE]](),
                        label_text = EC$LBL$CENSOR_DATE,
                        label_info = EC$INFO$CENSOR_DATE)
      })

      inputs[[EC$ID$RISK_FLAG]] <- shiny::reactive({
        input[[EC$ID$RISK_FLAG]]
      })

    }

    # Initialize variable labels reactive value
    var_labels <- shiny::reactiveVal(list())

    et <- shiny::reactive({
      if (enable_smq) {
        d <- filtered_table_dataset_smq()
      } else {
        d <- table_dataset()
      }
      pd <- pop_dataset()
      group_vars <- inputs[[EC$ID$GRP]]()
      hierarchy <- inputs[[EC$ID$HIERARCHY]]()
      min_percent <- inputs[[EC$ID$MIN_PERCENT]]()
      total <- inputs[[EC$ID$TOTAL_FLAG]]()

      event_group_var <- NULL
      event_group_total_val <- NULL
      event_date_var <- NULL
      origin_date_var <- NULL
      censor_date_var <- NULL
      compute_risk <- FALSE

      if (show_event_group_by) {
        event_group_var <- inputs[[EC$ID$EVENT_GROUP]]()
        if (!is.null(event_group_totals) &&
            length(event_group_var) == 1 &&
            event_group_var %in% names(event_group_totals)) {
           event_group_total_val <- event_group_totals[[event_group_var]]
        }
      } else if (show_time_at_risk_options) {
        event_date_var <- inputs[[EC$ID$EVENT_DATE]]()
        origin_date_var <- inputs[[EC$ID$ORIGIN_DATE]]()
        censor_date_var <- inputs[[EC$ID$CENSOR_DATE]]()
        compute_risk <- inputs[[EC$ID$RISK_FLAG]]()
      }

      # Store variable labels for information display in final HTML
      combined_labels <- c(get_lbls_robust(d), get_lbls_robust(pd))
      var_labels(combined_labels[!duplicated(names(combined_labels))])

      selected_vars <- c(hierarchy, group_vars, event_group_var)
      pop_flag_vars <- NULL

      if (show_pop_flag_selection) {
        pop_flag_vars <- inputs[[EC$ID$POP_FLAG_VARS]]()
        pop_flags_after_groups <- inputs[[EC$ID$POP_FLAGS_AFTER_GROUPS]]()

        if (!is.null(pop_flag_vars) && length(pop_flag_vars) > 0) {
          pd <- process_pop_flag_vars(pd, pop_flag_vars)

          group_vars <- if (pop_flags_after_groups) c(group_vars, ".pop_group") else c(".pop_group", group_vars)
          selected_vars <- c(selected_vars, pop_flag_vars)
        }
      }

      # Helper: checks whether a value is actually "provided"
      is_provided <- function(x) {
        checkmate::test_string(x, min.chars = 1)
      }

      shiny::validate(
        shiny::need(
          checkmate::test_data_frame(d, min.rows = 1),
          EC$MSG$VALIDATE$NO_TABLE_ROWS
        ),
        shiny::need(
          checkmate::test_data_frame(pd, min.rows = 1),
          EC$MSG$VALIDATE$NO_POP_ROWS
        ),
        shiny::need(
          checkmate::test_character(group_vars, min.chars = 1, min.len = 1, max.len = 3),
          EC$MSG$VALIDATE$NO_GRP
        ),
        shiny::need(
          checkmate::test_character(hierarchy, min.chars = 1, min.len = 1, max.len = 4),
          EC$MSG$VALIDATE$NO_HIERARCHY
        ),
        shiny::need(
          checkmate::test_number(min_percent, na.ok = FALSE, lower = 0, upper = 100),
          EC$MSG$VALIDATE$NO_MIN_PERCENT
        ),
        shiny::need(
          checkmate::test_set_equal(selected_vars, unique(selected_vars), ordered = TRUE),
          EC$MSG$VALIDATE$VAR_OVERLAP
        ),
        shiny::need(
          checkmate::test_disjunct(event_date_var, origin_date_var),
          EC$MSG$VALIDATE$EVENT_ORIG_CLASH
        ),
        shiny::need(
          checkmate::test_disjunct(event_date_var, censor_date_var),
          EC$MSG$VALIDATE$EVENT_CENSOR_CLASH
        ),
        shiny::need(
          checkmate::test_disjunct(origin_date_var, censor_date_var),
          EC$MSG$VALIDATE$ORIG_CENSOR_CLASH
        ),
        shiny::need(
          (!compute_risk || is_provided(event_date_var)) &&
            (!(is_provided(origin_date_var) || is_provided(censor_date_var)) || is_provided(event_date_var)),
          EC$MSG$VALIDATE$NO_EVENT_DATE
        ),
        shiny::need(
          !compute_risk || is_provided(origin_date_var),
          EC$MSG$VALIDATE$NO_ORIGIN_DATE
        ),
        shiny::need(
          !compute_risk || is_provided(censor_date_var),
          EC$MSG$VALIDATE$NO_CENSOR_DATE
        ),
        shiny::need(
          !checkmate::test_choice(event_group_var, hierarchy, null.ok = FALSE),
          EC$MSG$VALIDATE$EVENT_GRP_CLASH
        )
      )

      # Associate labels attribute to hierarchy column names
      hierarchy_labels <- get_lbls_robust(d)[hierarchy]
      attr(hierarchy, "labels") <- unlist(hierarchy_labels)

      # Show a progress bar for the remainder of the execution of this reactive
      # This bar does not really progress; it just disappears once we're through
      p <- shiny::Progress$new(session = session)
      on.exit(p$close())
      p$set(message = "1) Processing data", value = 0.50)

      remove_rows_under_min_percent <- inputs[[EC$ID$REMOVE_ROWS_UNDER_MIN_PERCENT]]()

      table_kind <- compute_events_table_kind(event_group_var, compute_risk)
      
      t <- NULL
      if (table_kind == "vanilla") {
        t <- list(df = NULL, meta = NULL, use_new_render_function = TRUE)
        t[["meta"]] <- compute_events_table_metadata_for_all_table_kinds(
          event_df = d,
          pop_df = pd,
          subjid_var = subjid_var,
          hierarchy = hierarchy, 
          group_vars = group_vars, 
          pop_flag_vars = pop_flag_vars,
          event_group_var = event_group_var,
          worst_event_group_vars = worst_event_group_vars,
          total = total,
          event_group_total_val = event_group_total_val,
          compute_risk = compute_risk,
          min_percent = min_percent
        )
        
        t[["df"]] <- compute_events_table_vanilla(
          event_df = d,
          pop_df = pd,
          subjid_var = subjid_var,
          hierarchy = hierarchy, 
          group_vars = group_vars,
          total = total,
          min_percent = min_percent,
          remove_rows_under_min_percent = remove_rows_under_min_percent
        )
      } else {
        stopifnot(table_kind %in% c("event group", "time at risk")) # TODO: accelerate remaining table kinds
        t <- compute_events_table_original(
          event_df = d,
          pop_df = pd,
          hierarchy = hierarchy,
          group_vars = group_vars,
          subjid_var = subjid_var,
          pop_flag_vars = pop_flag_vars,
          event_group_var = event_group_var,
          worst_event_group_vars = worst_event_group_vars,
          origin_date_var = origin_date_var,
          censor_date_var = censor_date_var,
          event_date_var = event_date_var,
          total = total,
          total_group_val = "Total",
          event_group_total_val = event_group_total_val,
          compute_risk = compute_risk,
          any_event_text = any_event_text,
          min_percent = min_percent,
          remove_rows_under_min_percent = remove_rows_under_min_percent
        )
        t[["use_new_render_function"]] <- FALSE
      }
            
      t
    })

    render_completion_callback <- sprintf("
    <script>
    requestAnimationFrame(() => { // repaint preceding the table render
      requestAnimationFrame(() => { // repaint following the table render
        Shiny.setInputValue('%s', 'done', {priority: 'event'});
      });
    });
    </script>
    ", ns(EC$ID$RENDER_COMPLETION_CALLBACK))

    table_progress_bars <- list() # keep a list of progress bars to cope with trigger-happy users

    shiny::observeEvent(input[[EC$ID$RENDER_COMPLETION_CALLBACK]], {
      for (p in table_progress_bars) p$close()
      table_progress_bars <<- list()
    })

    output[[EC$ID$TABLE]] <- shiny::renderUI({
      on_cell_click = sprintf("let cell = event.target.closest('td');
if(cell){
  let row_id = Number(cell.closest('tr').getAttribute('row-id'));
  let col_name = cell.getAttribute('column');
  if(row_id != null && col_name != null){
    Shiny.setInputValue('%s', {row_id: row_id, column: col_name}, {priority: 'event'});
  }
}",  ns("cell_click"))
      
      et <- et()
      var_labels <- var_labels()

      # Start a progress bar and leave its cleanup to the `input[[EC$ID$RENDER_COMPLETION_CALLBACK]]` observer
      p <- shiny::Progress$new(session = session)
      table_progress_bars[[length(table_progress_bars) + 1]] <<- p
      on.exit(p$inc(amount = 0.3))
      p$set(message = "2) Generating & Rendering Table", value = 0.2)
      
      text_sink <- local({
        res <- character(0) 
        return(
          list(
            collect = function(s) res[[length(res) + 1]] <<- s,
            output = function() paste(res, collapse = "")
          )
        )
      })

      sort_wide_format_event_table_to_HTML(
        text_sink[["collect"]],
        et,
        var_labels,
        on_cell_click
      )

      if (et[["use_new_render_function"]]) {
        HTML_from_table(
          text_sink[["collect"]],
          et,
          var_labels,
          on_cell_click
        )
      } else {
        sort_wide_format_event_table_to_HTML(
          text_sink[["collect"]],
          et,
          var_labels,
          on_cell_click
        )
      }

      text_sink[["collect"]](render_completion_callback)

      text_html <- text_sink[["output"]]()
      
      res <- shiny::HTML(text_html)
      
      res <- list(res, hierarchical_count_table_dep(), 
                  # NOTE: we insert the shiny::icon dependency to match its manual insertion here: #manual_shiny_icon
                  htmltools::htmlDependencies(shiny::icon("table")))
  
      return(res)
    })

    # Table download module
    mod_export_counttable_server(
      module_id = EC$ID$TAB_DOWNLOAD,
      dataset = et,
      intended_use_label = intended_use_label
    )

    if (show_modal_on_click) {
      shiny::observeEvent(input[["cell_click"]], {
        row <- input[["cell_click"]][["row_id"]]
        col <- input[["cell_click"]][["column"]]

        has_event_group <- if (show_event_group_by) {
          length(inputs[[EC$ID$EVENT_GROUP]]()) > 0
        } else {
          FALSE
        }

        if (has_event_group) {
          nested_cols <- strsplit(col, EC$VAL$SPECIAL_CHAR, fixed = TRUE)[[1]]
          level_1 <- paste(head(nested_cols, -1), collapse = EC$VAL$SPECIAL_CHAR)
          level_2 <- tail(nested_cols, 1)
          subj_ids <- et()[["df"]][[level_1]][[row]][[level_2]][["subjid"]]
        } else {
          subj_ids <- et()[["df"]][[col]][[row]][["subjid"]]
        }

        # Only run when subjects defined in the cell
        if (length(subj_ids) > 0) {

          # Ensure that non-breaking spaces are converted back to ordinary spaces
          subj_ids <- gsub("\u00A0", " ", subj_ids)

          id_elements <- vector(mode = "list", length = (length(subj_ids) * 2) - 1)
          for (idx in seq_along(subj_ids)) {
            link_idx <- (idx * 2) - 1
            comma_idx <- link_idx + 1
            id_elements[[link_idx]] <- shiny::a(subj_ids[[idx]], "data-id" = subj_ids[[idx]])
            if (idx < length(subj_ids)) id_elements[[comma_idx]] <- ","
          }

          input_id <- ns("clicked_sbj")

          d <- shiny::modalDialog(
            shiny::div(
              id = ns("sbj_list"),
              shiny::h3("Participants"),
              do.call(shiny::p, id_elements),
              onclick = sprintf("(function(event){Shiny.setInputValue('%s', event.target.getAttribute('data-id'), {priority: 'event'});})(event)", input_id)
            )
          )
          shiny::showModal(d)
        }
      })
    }

    # Jumping and communication
    shiny::observeEvent(input[["clicked_sbj"]], {
      shiny::req(checkmate::test_string(input[["clicked_sbj"]], na.ok = FALSE, min.chars = 1, null.ok = FALSE))
      shiny::removeModal()
      on_sbj_click_fun()
    })

    res <- list(
      subj_id = shiny::reactive({
        shiny::req(checkmate::test_string(input[["clicked_sbj"]], na.ok = FALSE, min.chars = 1, null.ok = FALSE))
        input[["clicked_sbj"]]
      })
    )

    if (isTRUE(getOption("shiny.testmode"))) do.call(shiny::exportTestValues, as.list(environment()))

    res
  }

  shiny::moduleServer(
    id = id,
    module = mod
  )
}

#' Hierarchical Count Table Module
#'
#' @param module_id `[character(1)]`
#'
#' Module Shiny id.
#'
#' @param table_dataset_name `[character(1)]`
#'
#' Name of the event dataset.
#'
#' @param pop_dataset_name `[character(1)]`
#'
#' Name of the population dataset.
#'
#' @param subjid_var `[character(1)]`
#'
#' A string representing the participant identifier column in both datasets.
#'
#' @param show_pop_flag_selection `[logical(1)]`
#'
#' A flag to indicate whether to show the population flag selection. Other associated arguments are `default_pop_flags`
#' and `pop_flag_choices`.
#'
#' @param show_event_group_by `[logical(1)]`
#'
#' A flag to indicate whether to show the event by-group selection. This takes precedence over
#' `show_time_at_risk_options`, both cannot be shown together.
#'
#' @param show_time_at_risk_options `[logical(1)]`
#'
#' A flag to indicate whether to show the time at risk related user selections (event/origin/censor
#' date selections, and time at risk checkbox). This is ignored when `show_event_group_by` is `TRUE`,
#' both cannot be shown together.
#'
#' @param show_modal_on_click `[logical(1)]`
#'
#' A flag to indicate whether clicking a table cell should display a modal dialog with the participant IDs.
#'
#' @param default_hierarchy `[character(1:4) | NULL]`
#'
#' Optional character vector specifying the default hierarchy variables.
#' Variables must be columns in `table_dataset_name`. Up to four variables
#' can be selected, and their order determines the nesting order in the table.
#'
#' @param hierarchy_choices `[character(1+) | NULL]`
#'
#' A character vector specifying the possible choices for the hierarchy variables selection (optional).
#' If it is not specified then all factor and character variables from the event data will be used.
#'
#' @param default_group `[character(1|2) | NULL]`
#'
#' A default value for the group variables selection (optional).
#'
#' @param group_choices `[character(1+) | NULL]`
#'
#' A character vector specifying the possible choices for the group variables selection (optional).
#' If it is not specified then all factor and character variables from the population data will be used.
#'
#' @param default_total `[logical(1)]`
#'
#' A default value for checkbox determining whether to add a total group column.
#'
#' @param default_min_percent `[numeric(1)]`
#'
#' Initial minimum percentage threshold, between 0 and 100. The threshold is
#' applied separately to each displayed group cell. Cells below the threshold
#' show a dash instead of their count and percentage. The default is `0`.
#'
#' @param default_remove_rows_under_min_percent `[logical(1)]`
#'
#' Initial setting controlling whether to remove hierarchy rows for which no
#' displayed group cell meets `default_min_percent`. When `FALSE`, the rows
#' remain visible and only cells below the threshold are replaced by a dash.
#'
#' @param default_pop_flags `[character(1+) | NULL]`
#'
#' A vector of variable names from the population dataset, used as the default for selected population flag variables
#' (optional).
#'
#' Participants are identified as being within a population when the value of the flag variable is `"Y"`.
#'
#' Not applicable when `show_pop_flag_selection` is `FALSE`.
#'
#' @param pop_flag_choices `[character(1+) | NULL]`
#'
#' A vector of variable names from the population dataset, specifying the possible choices for the population flag
#' variables (optional). If it is not specified then all `FL` suffixed factor and character variables from the
#' population dataset will be used.
#'
#' Participants are identified as being within a population when the value of the flag variable is `"Y"`.
#'
#' Not applicable when `show_pop_flag_selection` is `FALSE`.
#'
#' @param default_pop_flags_after_groups `[logical(1)]`
#'
#' A flag specifying the default value for the checkbox that determines whether to show the population flags after the
#' group variables.
#'
#' Not applicable when `show_pop_flag_selection` is `FALSE`.
#'
#' @param default_event_group `[character(1) | NULL]`
#'
#' A default value for the event group variable selection.
#'
#' @param event_group_choices `[character(1+) | NULL]`
#'
#' A character vector specifying the possible choices for the event group variable selection (optional).
#' If it is not specified then all factor and character variables from the event data will be used.
#'
#' @param event_group_totals `[character(1+) | NULL]`
#'
#' A named vector of totals column header text to be used for event group variables (e.g.
#' `c(ATOXGR = "All Grades", ASEV = "Any Severity")`). The names correspond to the event group variable names. An event
#' group totals column will only be displayed for those event group variables that have been specified here.
#'
#' @param worst_event_group_vars `[character(1+) | NULL]`
#'
#' A character vector specifying those event group variables for which worst value should be considered (optional).
#' Worst value is interpreted as the highest value in the underlying integer representation of the event group variable
#' as a factor. Missing values (`NA`) will be considered as worst case; if this is not the desired functionality then
#' the event data should be pre-processed to re-code `NA` as a value with the appropriate factor level.
#'
#' Note that the worst value for a participant can change depending on the hierarchy level since more events are
#' considered the higher up the hierarchy level you go.
#'
#' @param default_event_date `[character(1) | NULL]`
#'
#' A default value for the event date variable selection (optional). Not applicable when
#' `show_time_at_risk_options` is `FALSE`.
#'
#' @param event_date_choices `[character(1+) | NULL]`
#'
#' A character vector specifying the possible choices for the event date variable selection (optional).
#' If it is not specified then all variables of class "Date" from the event data will be used.
#' Not applicable when `show_time_at_risk_options` is `FALSE`.
#'
#' @param default_origin_date `[character(1) | NULL]`
#'
#' A default value for the origin date variable selection (optional). Not applicable when
#' `show_time_at_risk_options` is `FALSE`.
#'
#' @param origin_date_choices `[character(1+) | NULL]`
#'
#' A character vector specifying the possible choices for the origin date variable selection (optional).
#' If it is not specified then all variables of class "Date" from the population data will be used.
#' Not applicable when `show_time_at_risk_options` is `FALSE`.
#'
#' @param default_censor_date `[character(1) | NULL]`
#'
#' A default value for the censor date variable selection (optional). Not applicable when
#' `show_time_at_risk_options` is `FALSE`.
#'
#' @param censor_date_choices `[character(1+) | NULL]`
#'
#' A character vector specifying the possible choices for the censor date variable selection (optional).
#' If it is not specified then all variables of class "Date" from the population data will be used.
#' Not applicable when `show_time_at_risk_options` is `FALSE`.
#'
#' @param default_risk `[logical(1)]`
#'
#' A default value for the checkbox determining whether to calculate time at risk. Not
#' applicable when `show_time_at_risk_options` is `FALSE`.
#'
#' @param smq_name `[character(1)]`
#'
#' Name of the derived SMQ hierarchy variable. The variable is created from
#' the columns listed in `smq_vars`. Defaults to `"SMQ"`.
#'
#' @param smq_vars `[character(1+) | NULL]`
#'
#' Optional character vector of columns in `table_dataset_name` containing
#' SMQ indicators or categories. When supplied together with `smq_name`, an
#' additional SMQ hierarchy variable is available for selection. If `NULL`,
#' no SMQ hierarchy is created.
#'
#' @param smq_na_label `[character(1)]`
#'
#' Label used for the derived SMQ hierarchy variable (`smq_name`) when the
#' source values in `smq_vars` are missing/`NA` for a participant. Defaults to
#' `"Other"`.
#'
#' @param udaec_name `[character(1)]`
#'
#' Name of the derived UDAEC hierarchy variable. Defaults to `"UDAEC"`.
#' This argument is used together with `udaec_list`.
#'
#' @param udaec_list `[list | NULL]`
#'
#' Optional named list defining UDAEC categories. The names of the list are the
#' UDAEC category labels, and must be unique and non-empty. Each element must
#' be a list containing at least one of the following definitions:
#' No other entries are allowed.
#' \itemize{
#'   \item `smq_vars`: A character vector of SMQ source column names. These
#'   columns must also be included in the top-level `smq_vars` argument.
#'   \item `pt_var` and `pt_values`: The event-data column containing preferred
#'   terms and an atomic vector of values identifying the preferred terms for
#'   the category. `pt_var` must be a column in `table_dataset_name`, and both
#'   fields must be supplied together.
#' }
#' A category may contain either definition or both definitions. The
#' `udaec_list` argument requires a non-`NULL` top-level `smq_vars` argument,
#' and `udaec_name` defines the name of the derived UDAEC hierarchy variable.
#' For example:
#' \preformatted{
#' udaec_list <- list(
#'   "Cardiac disorders" = list(
#'     smq_vars = "SMQ01NAM",
#'     pt_var = "AEDECOD",
#'     pt_values = c("Atrial fibrillation", "Myocardial infarction")
#'   ),
#'   "Renal disorders" = list(
#'     pt_var = "AEDECOD",
#'     pt_values = c("Acute kidney injury")
#'   )
#' )
#' }
#' When supplied, the derived UDAEC variable is available as a hierarchy
#' selection and its categories can be filtered in the module UI.
#'
#' @param udaec_na_label `[character(1)]`
#'
#' Label used for the derived UDAEC hierarchy variable (`udaec_name`) for
#' participants that do not match any of the categories defined in `udaec_list`.
#' Defaults to `"Other"`.
#'
#' @param any_event_text `[character(1)]`
#'
#' A string specifying the text to be displayed in the table row for participants with any event.
#' Defaults to `"Participants with any event"`.
#'
#' @param intended_use_label `[character(1) | NULL]`
#'
#' Either a string indicating the intended use for export, or NULL. The provided label will be displayed
#' prior to the download and will also be included in the exported file.
#'
#' @param receiver_id `[character(1) | NULL]`
#'
#' Unique identifier for the module receiving the selected participant ID in the data listing. This ID must be present
#' in the app or be NULL.
#'
#' @keywords main
#'
#' @export
mod_hierarchical_count_table <- function(
    module_id,
    table_dataset_name,
    pop_dataset_name,
    subjid_var = "USUBJID",
    show_pop_flag_selection = FALSE,
    show_event_group_by = FALSE,
    show_time_at_risk_options = FALSE,
    show_modal_on_click = TRUE,

    default_hierarchy = NULL,
    hierarchy_choices = NULL,
    default_group = NULL,
    group_choices = NULL,
    default_total = TRUE,
    default_min_percent = 0,
    default_remove_rows_under_min_percent = FALSE,

    default_pop_flags = NULL,
    pop_flag_choices = NULL,
    default_pop_flags_after_groups = FALSE,

    default_event_group = NULL,
    event_group_choices = NULL,
    event_group_totals = NULL,
    worst_event_group_vars = NULL,

    default_event_date = NULL,
    event_date_choices = NULL,
    default_origin_date = NULL,
    origin_date_choices = NULL,
    default_censor_date = NULL,
    censor_date_choices = NULL,
    default_risk = FALSE,

    smq_name = "SMQ",
    smq_vars = NULL,
    smq_na_label = "Other",
    udaec_name = "UDAEC",
    udaec_list = NULL,
    udaec_na_label = "Other",

    any_event_text = "Participants with any event",
    intended_use_label = "Use only for internal review and monitoring during the conduct of clinical trials.",
    receiver_id = NULL
) {

  mod <- list(
    ui = function(module_id) {
      hierarchical_count_table_ui(
        id = module_id,
        show_pop_flag_selection = show_pop_flag_selection,
        show_event_group_by = show_event_group_by,
        show_time_at_risk_options = show_time_at_risk_options,
        default_pop_flags_after_groups = default_pop_flags_after_groups,
        default_total = default_total,
        default_risk = default_risk,
        default_min_percent = default_min_percent,
        default_remove_rows_under_min_percent = default_remove_rows_under_min_percent,
        enable_smq = if (!is.null(smq_vars) && !is.null(smq_name)) TRUE else FALSE
      )
    },
    server = function(afmm) {
      if (is.null(receiver_id)) {
        on_sbj_click_fun <- function() NULL
      } else {
        on_sbj_click_fun <- function() {
          afmm[["utils"]][["switch2mod"]](receiver_id)
        }
      }

      hierarchical_count_table_server(
        id = module_id,
        table_dataset = shiny::reactive(afmm[["filtered_dataset_list"]]()[[
          table_dataset_name
        ]]),
        pop_dataset = shiny::reactive(afmm[["filtered_dataset_list"]]()[[
          pop_dataset_name
        ]]),
        subjid_var = subjid_var,
        show_pop_flag_selection = show_pop_flag_selection,
        show_event_group_by = show_event_group_by,
        show_time_at_risk_options = show_time_at_risk_options,
        show_modal_on_click = show_modal_on_click,
        on_sbj_click_fun = on_sbj_click_fun,
        default_hierarchy = default_hierarchy,
        hierarchy_choices = hierarchy_choices,
        default_group = default_group,
        group_choices = group_choices,

        default_pop_flags = default_pop_flags,
        pop_flag_choices = pop_flag_choices,

        default_event_group = default_event_group,
        event_group_choices = event_group_choices,
        event_group_totals = event_group_totals,
        worst_event_group_vars = worst_event_group_vars,

        default_event_date = default_event_date,
        event_date_choices = event_date_choices,
        default_origin_date = default_origin_date,
        origin_date_choices = origin_date_choices,
        default_censor_date = default_censor_date,
        censor_date_choices = censor_date_choices,

        smq_name = smq_name,
        smq_vars = smq_vars,
        smq_na_label = smq_na_label,
        udaec_name = udaec_name,
        udaec_list = udaec_list,
        udaec_na_label = udaec_na_label,

        any_event_text = any_event_text,
        intended_use_label = intended_use_label
      )
    },
    module_id = module_id,
    meta = list(
      dataset_info = list(
        all = unique(c(table_dataset_name, pop_dataset_name)),
        subject_level = ifelse(length(pop_dataset_name) == 0, character(0), pop_dataset_name)
      ),
      check_mod_fn = function(afmm, datasets) {
        check_mod_hierarchical_count_table(
          afmm, datasets, module_id, table_dataset_name, pop_dataset_name, subjid_var,
          show_pop_flag_selection, show_event_group_by, show_time_at_risk_options, show_modal_on_click,
          default_hierarchy, hierarchy_choices, default_group, group_choices, default_total, default_min_percent,
          default_remove_rows_under_min_percent, default_pop_flags, pop_flag_choices, default_pop_flags_after_groups,
          default_event_group, event_group_choices, event_group_totals, worst_event_group_vars,
          default_event_date, event_date_choices, default_origin_date, origin_date_choices,
          default_censor_date, censor_date_choices, default_risk,
          smq_name, smq_vars, smq_na_label, udaec_name, udaec_list, udaec_na_label,
          any_event_text, intended_use_label, receiver_id
        )
      }
    )
  )
  mod
}

# hierarchical table module interface description ----
# TODO: Fill in
mod_hierarchical_count_table_API_docs <- list(
  "Hierarchical count table",
  module_id = "",
  table_dataset_name = "",
  pop_dataset_name = "",
  subjid_var = "",
  show_pop_flag_selection = "",
  show_event_group_by = "",
  show_time_at_risk_options = "",
  show_modal_on_click = "",
  default_hierarchy = "",
  hierarchy_choices = "",
  default_group = "",
  group_choices = "",
  default_total = "",
  default_min_percent = "",
  default_remove_rows_under_min_percent = "",
  default_pop_flags = "",
  pop_flag_choices = "",
  default_pop_flags_after_groups = "",
  default_event_group = "",
  event_group_choices = "",
  event_group_totals = "",
  worst_event_group_vars = "",
  default_event_date = "",
  event_date_choices = "",
  default_origin_date = "",
  origin_date_choices = "",
  default_censor_date = "",
  censor_date_choices = "",
  default_risk = "",
  smq_name = "",
  smq_vars = "",
  smq_na_label = "",
  udaec_name = "",
  udaec_list = list(""),
  udaec_na_label = "",
  any_event_text = "",
  intended_use_label = "",
  receiver_id = ""
)

# Note: When manual check flag is set, then checks related to other flags are not processed
mod_hierarchical_count_table_API_spec <- TC$group(
  module_id = TC$mod_ID(),
  table_dataset_name = TC$dataset_name(),
  pop_dataset_name = TC$dataset_name(),
  subjid_var = TC$col("pop_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("subjid_var"),
  show_pop_flag_selection = TC$logical(),
  show_event_group_by = TC$logical(),
  show_time_at_risk_options = TC$logical(),
  show_modal_on_click = TC$logical(),
  default_hierarchy = TC$character() |> TC$flag("zero_or_more", "optional"),
  hierarchy_choices = TC$col("table_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  default_group = TC$col("pop_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("optional"),
  group_choices = TC$col("pop_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  default_total = TC$logical(),
  default_min_percent = TC$numeric(min = 0, max = 100),
  default_remove_rows_under_min_percent = TC$logical(),
  default_pop_flags = TC$col("pop_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  pop_flag_choices = TC$col("pop_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  default_pop_flags_after_groups = TC$logical(),
  default_event_group = TC$col("table_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("optional"),
  event_group_choices = TC$col("table_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  event_group_totals = TC$character() |> TC$flag("one_or_more", "optional", "named"),
  worst_event_group_vars = TC$col("table_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  default_event_date = TC$col("table_dataset_name", TC$date()) |> TC$flag("optional"),
  event_date_choices = TC$col("table_dataset_name", TC$date()) |> TC$flag("zero_or_more", "optional"),
  default_origin_date = TC$col("pop_dataset_name", TC$date()) |> TC$flag("optional"),
  origin_date_choices = TC$col("pop_dataset_name", TC$date()) |> TC$flag("zero_or_more", "optional"),
  default_censor_date = TC$col("pop_dataset_name", TC$date()) |> TC$flag("optional"),
  censor_date_choices = TC$col("pop_dataset_name", TC$date()) |> TC$flag("zero_or_more", "optional"),
  default_risk = TC$logical(),
  smq_name = TC$character() |> TC$flag("optional"),
  smq_vars = TC$col("table_dataset_name", TC$or(TC$character(), TC$factor())) |> TC$flag("zero_or_more", "optional"),
  smq_na_label = TC$character() |> TC$flag("optional"),
  udaec_name = TC$character() |> TC$flag("optional"),
  udaec_list = TC$group() |> TC$flag("manual_check", "one_or_more", "optional", "named"),
  udaec_na_label = TC$character() |> TC$flag("optional"),
  any_event_text = TC$character() |> TC$flag("manual_check"),
  intended_use_label = TC$character() |> TC$flag("optional"),
  receiver_id = TC$character() |> TC$flag("optional")
) |>
  TC$attach_docs(mod_hierarchical_count_table_API_docs)


validate_smq_udaec_args <- function(smq_name, smq_vars, udaec_name, udaec_list, event_data = NULL) {
  if (!is.null(smq_vars)) {
    checkmate::assert_character(
      smq_vars,
      min.len = 1,
      any.missing = FALSE,
      unique = TRUE
    )
    checkmate::assert_string(smq_name, min.chars = 1)
  }

  if (!is.null(udaec_list)) {
    checkmate::assert_list(udaec_list, types = "list", min.len = 1)
    checkmate::assert_character(
      names(udaec_list),
      min.len = 1,
      min.chars = 1,
      any.missing = FALSE,
      unique = TRUE
    )
    checkmate::assert_string(udaec_name, min.chars = 1)
    checkmate::assert_true(!is.null(smq_vars))

    for (definition in udaec_list) {
      checkmate::assert_list(definition)
      checkmate::assert_subset(
        names(definition),
        choices = c("smq_vars", "pt_var", "pt_values")
      )

      has_smq_definition <- !is.null(definition[["smq_vars"]])
      has_pt_definition <- !is.null(definition[["pt_var"]]) ||
        !is.null(definition[["pt_values"]])
      checkmate::assert_true(has_smq_definition || has_pt_definition)

      if (has_smq_definition) {
        checkmate::assert_character(
          definition[["smq_vars"]],
          min.len = 1,
          any.missing = FALSE
        )
        checkmate::assert_subset(definition[["smq_vars"]], choices = smq_vars)
      }

      if (has_pt_definition) {
        checkmate::assert_string(definition[["pt_var"]], min.chars = 1)
        checkmate::assert_atomic_vector(
          definition[["pt_values"]],
          min.len = 1,
          any.missing = FALSE
        )
        if (!is.null(event_data)) {
          checkmate::assert_true(
            definition[["pt_var"]] %in% names(event_data),
            .var.name = sprintf(
              "`pt_var` column `%s` in the event dataset",
              definition[["pt_var"]]
            )
          )
        }
      }
    }
  }

  invisible(NULL)
}


check_mod_hierarchical_count_table <- function(
    afmm, datasets, module_id, table_dataset_name, pop_dataset_name, subjid_var,
    show_pop_flag_selection, show_event_group_by, show_time_at_risk_options, show_modal_on_click,
    default_hierarchy, hierarchy_choices, default_group, group_choices, default_total, default_min_percent,
    default_remove_rows_under_min_percent, default_pop_flags, pop_flag_choices, default_pop_flags_after_groups,
    default_event_group, event_group_choices, event_group_totals, worst_event_group_vars,
    default_event_date, event_date_choices, default_origin_date, origin_date_choices,
    default_censor_date, censor_date_choices, default_risk,
    smq_name, smq_vars, smq_na_label, udaec_name, udaec_list, udaec_na_label,
    any_event_text, intended_use_label, receiver_id
) {
  err <- CM$container()

  # TODO: Replace this function with a generic one that performs the checks based on mod_hierarchical_count_API_spec.
  # Something along the lines of OK <- CM$check_API(mod_hierarchical_count_API_spec, args = match.call(), err)

  OK <- check_mod_hierarchical_count_table_auto(
    afmm, datasets, module_id, table_dataset_name, pop_dataset_name, subjid_var,
    show_pop_flag_selection, show_event_group_by, show_time_at_risk_options, show_modal_on_click,
    default_hierarchy, hierarchy_choices, default_group, group_choices, default_total, default_min_percent,
    default_remove_rows_under_min_percent, default_pop_flags, pop_flag_choices, default_pop_flags_after_groups,
    default_event_group, event_group_choices, event_group_totals, worst_event_group_vars,
    default_event_date, event_date_choices, default_origin_date, origin_date_choices,
    default_censor_date, censor_date_choices, default_risk,
    smq_name, smq_vars, smq_na_label, udaec_name, udaec_list, udaec_na_label,
    any_event_text, intended_use_label, receiver_id, err
  )

  check_logical <- function(name, value) {
    CM$assert(
      err,
      is.logical(value) && length(value) == 1L && !is.na(value),
      sprintf("`%s` should be a non-missing logical value of length one.", name)
    )
  }

  check_string <- function(name, value) {
    CM$assert(
      err,
      is.character(value) && length(value) == 1L && !is.na(value) && nchar(value) > 0L,
      sprintf("`%s` should be a non-empty string.", name)
    )
  }

  check_optional_string <- function(name, value) {
    CM$assert(
      err,
      is.null(value) ||
        (is.character(value) && length(value) == 1L && !is.na(value) && nchar(value) > 0L),
      sprintf("`%s` should be NULL or a non-empty string.", name)
    )
  }

  check_logical("show_event_group_by", show_event_group_by)
  check_logical("show_time_at_risk_options", show_time_at_risk_options)
  check_logical("show_modal_on_click", show_modal_on_click)
  check_logical("default_total", default_total)
  check_logical("default_remove_rows_under_min_percent", default_remove_rows_under_min_percent)
  check_logical("default_risk", default_risk)

  CM$assert(
    err,
    (is.numeric(default_min_percent) &&
      length(default_min_percent) == 1L &&
      !is.na(default_min_percent) &&
      is.finite(default_min_percent) &&
      default_min_percent >= 0 &&
      default_min_percent <= 100),
    "`default_min_percent` should be a finite numeric value between 0 and 100."
  )

  check_string("any_event_text", any_event_text)
  check_optional_string("intended_use_label", intended_use_label)
  check_optional_string("receiver_id", receiver_id)
  check_optional_string("smq_name", smq_name)
  check_optional_string("udaec_name", udaec_name)

  # Event group totals argument - manual checks
  if (OK[["table_dataset_name"]]) {
    CM$assert(
      err,
      is.null(event_group_totals) || all(names(event_group_totals) %in% names(datasets[[table_dataset_name]])),
      "`event_group_totals` contains named elements whose names are not variables in the event dataset."
    )
  }

  # SMQ and UDAEC related arguments - manual checks
  if (all(OK[c("table_dataset_name", "smq_name", "smq_vars", "udaec_name")])) {
    event_data <- if (
      is.character(table_dataset_name) &&
      length(table_dataset_name) == 1L &&
      table_dataset_name %in% names(datasets)
    ) {
      datasets[[table_dataset_name]]
    } else {
      NULL
    }

    udaec_validation_error <- tryCatch(
      {
        validate_smq_udaec_args(
          smq_name = smq_name,
          smq_vars = smq_vars,
          udaec_name = udaec_name,
          udaec_list = udaec_list,
          event_data = event_data
        )
      },
      error = function(error) conditionMessage(error)
    )
    CM$assert(
      err,
      is.null(udaec_validation_error),
      sprintf("`udaec_list` and related SMQ/UDAEC parameters are inconsistent: %s",
              udaec_validation_error)
    )

    CM$assert(
      err,
      is.null(default_hierarchy) || all(default_hierarchy %in% c(names(datasets[[table_dataset_name]]), smq_name, udaec_name)),
      "`default_hierarchy` contains variables not present in the event dataset or derived SMQ/UDAEC variables."
    )
  }

  res <- err[["messages"]]
  return(res)
}

#' @keywords internal
hierarchical_count_table_dep <- function() {
  htmltools::htmlDependency(
    name = "hierarchical_count_table",
    version = "1.0",
    src = system.file("assets", package = "dv.tables", mustWork = TRUE),
    stylesheet = "css/hierarchical_count_table.css",
    script = "js/hierarchical_count_table.js"
  )
}
