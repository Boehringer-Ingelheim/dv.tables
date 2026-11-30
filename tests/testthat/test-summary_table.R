# Summary table tests

funcs_list <- list(
  n = length,
  mean = mean,
  sd = stats::sd,
  meanci = \(x) if (length(x) > 1L) stats::t.test(x, conf.level = 0.95)$conf.int else rep(NA_real_, 2L),
  geomean = \(x) if (all(x > 0)) exp(mean(log(x))) else NaN,
  min = min,
  max = max
)

fmts_list <- list(
  n = list(fmt = "%d", "n"),
  meansd = list(fmt = "%.1f (%.1f)", "mean", "sd"),
  meanci = list(fmt = "(%.2f, %.2f)", "meanci.1", "meanci.2"),
  geomean = list(fmt = "%.1f", "geomean"),
  minmax = list(fmt = "%.1f - %.1f", "min", "max")
)

labels_vector <- c(
  n = "n",
  meansd = "Mean (SD)",
  meanci = "Mean 95% CI",
  geomean = "Geometric Mean",
  minmax = "Min - Max"
)

rep_list <- list(
  n = list(list(pattern = "^NA$", replacement = "0")),
  meansd = list(
    list(pattern = "^NA \\(NA\\)$", replacement = SUMMTAB$VAL$EM_DASH),
    list(pattern = "\\(NA\\)$", replacement = sprintf("(%s)", SUMMTAB$VAL$EM_DASH))
  ),
  meanci = list(
    list(pattern = "^\\(NA, NA\\)$", replacement = SUMMTAB$VAL$EM_DASH),
    list(pattern = "^\\(NaN, NaN\\)$", replacement = "NE", info = "Not Estimable")
  ),
  geomean = list(
    list(pattern = "^NA$", replacement = SUMMTAB$VAL$EM_DASH),
    list(pattern = "^NaN$", replacement = "NE", info = "Not Estimable")
  ),
  minmax = list(list(pattern = "^NA - NA$", replacement = SUMMTAB$VAL$EM_DASH))
)

# Function to get choice values from HTML selection
html_choice_values <- function(html) {
  strsplit(html, "option ") |>
    unlist() |>
    grep("value=", x = _, value = TRUE) |>
    sub("value=\"([A-Z]+)\".*", "\\1", x = _)
}

# Function tests ----

local({

  set.seed(1)

  tbl_list <- list()
  tbl_list[["subj"]] <- c(rep("1", 4), rep("2", 3), rep("3", 2), rep("4", 1), rep("5", 3), rep("6", 4))
  tbl_list[["visit"]] <- as.character(c(1:4, 1:3, 1:2, 1, 1:3, 1:4))
  tbl_list[["aval"]] <- c(stats::runif(n = 4, min = 10, max = 20),
                          stats::runif(n = 3, min = 20, max = 30),
                          stats::runif(n = 2, min = 30, max = 40),
                          stats::runif(n = 1, min = 40, max = 50),
                          stats::runif(n = 2, min = 50, max = 60), NA_real_,
                          stats::runif(n = 3, min = 60, max = 70), NA_real_)
  tbl_list[["flag"]] <- ifelse(stats::runif(n = length(tbl_list[["subj"]])) < 0.6, "Y", NA_character_)

  # Create analysis dataset with two parameters
  alt_df <- dplyr::mutate(as.data.frame(tbl_list), param = "ALT")
  ast_df <- dplyr::mutate(alt_df, param = "AST")
  tbl_df <- rbind(alt_df, ast_df)

  pop_df <- data.frame(
    subj = as.character(1:6),
    arm = c(rep("A", 3), rep("B", 2), "C"),
    sex = ifelse(stats::runif(n = 6) < 0.5, "M", "F")
  )

  tbl_df <- tbl_df |> chr2factor()
  pop_df <- pop_df |> chr2factor()

  attr(tbl_df$aval, "label") <- "Analysis Value"
  attr(tbl_df$flag, "label") <- "Flag"

  # Get variable labels for information display in final HTML
  combined_labels <- c(get_lbls_robust(pop_df), get_lbls_robust(tbl_df))
  var_labels <- combined_labels[!duplicated(names(combined_labels))]

  # Multiple group and row variables; numerical and categorical analysis variable;
  # total group; categorical counts; big N denominator
  st1_compute <- summtab_compute(
    tbl_df,
    pop_df,
    anl_vars = c("aval", "flag"),
    group_vars = c("arm", "sex"),
    row_vars = c("param", "visit"),
    pop_flag_vars = NULL,
    subjid_var = "subj",
    stats_functions = funcs_list,
    stats_formats = fmts_list,
    stats_labels = labels_vector,
    stats_replace = rep_list,
    total = TRUE,
    total_group_val = "All",
    drop_na = FALSE,
    drop_empty_rows = FALSE,
    drop_empty_cols = FALSE,
    show_category_n = TRUE,
    denom = "N",
    aggregate_func_name = "dplyr::first"
  )

  st1_html <- summtab_html_table(st1_compute, var_labels)

  test_that(vdoc[["add_spec"]](
    "generate summary table (compare with snapshot)",
    c(specs$summary_table$numerical_summary,
      specs$summary_table$categorical_summary,
      specs$summary_table$pop_groups,
      specs$summary_table$row_groups,
      specs$summary_table$stats_functions,
      specs$summary_table$stats_format,
      specs$summary_table$stats_labels,
      specs$summary_table$stats_replace,
      specs$summary_table$total_pop_group,
      specs$summary_table$total_pop_group_label,
      specs$summary_table$categorical_n,
      specs$summary_table$drop_numerical_na,
      specs$summary_table$denominator)
  ), {
    expect_snapshot(st1_compute)
    expect_snapshot(st1_html)
  })

  # Single group and row variables; numerical and categorical analysis variable;
  # aggregation done over visits; categorical NA values dropped;
  # no total group; no categorical counts; small n denominator
  st2_compute <- summtab_compute(
    tbl_df,
    pop_df,
    anl_vars = c("aval", "flag"),
    group_vars = "arm",
    row_vars = "param",
    pop_flag_vars = NULL,
    subjid_var = "subj",
    stats_functions = funcs_list,
    stats_formats = fmts_list,
    stats_labels = labels_vector,
    stats_replace = rep_list,
    total = FALSE,
    drop_na = TRUE,
    drop_empty_rows = FALSE,
    drop_empty_cols = FALSE,
    show_category_n = FALSE,
    denom = "n",
    aggregate_func_name = "dplyr::first"
  )

  st2_html <- summtab_html_table(st2_compute, var_labels)

  test_that(vdoc[["add_spec"]](
    "generate aggregated summary table (compare with snapshot)",
    c(specs$summary_table$numerical_summary,
      specs$summary_table$categorical_summary,
      specs$summary_table$pop_groups,
      specs$summary_table$row_groups,
      specs$summary_table$stats_functions,
      specs$summary_table$stats_format,
      specs$summary_table$stats_labels,
      specs$summary_table$stats_replace,
      specs$summary_table$total_pop_group,
      specs$summary_table$total_pop_group_label,
      specs$summary_table$drop_categorical_na,
      specs$summary_table$drop_numerical_na,
      specs$summary_table$denominator,
      specs$summary_table$row_aggregate)
  ), {
    expect_snapshot(st2_compute)
    expect_snapshot(st2_html)
  })

})

local({
  # Cross-over population example

  tbl_df <- data.frame(
    subj = c(rep("1", 3), rep("2", 3), rep("3", 3),
             rep("4", 2), rep("5", 2), rep("6", 2)),
    arm = c(c("A", "B", "C"), c("B", "C", "A"), c("C", "A", "B"),
            c("A", "B"), c("B", "C"), c("C", "A")),
    visit = c(rep(c("V1", "V2", "V3"), 3),
              rep(c("V1", "V2"), 3)),
    param = rep("XYZ", 15),
    aval = c(c(1, 2, 3), c(5, 6, 7), c(9, 10, 11),
             c(20, 21), c(24, 25), c(28, 29))
  )

  pop_df <- data.frame(
    subj = c(rep("1", 3), rep("2", 3), rep("3", 3),
             rep("4", 2), rep("5", 2), rep("6", 2)),
    arm = c(c("A", "B", "C"), c("B", "C", "A"), c("C", "A", "B"),
            c("A", "B"), c("B", "C"), c("C", "A")),
    sex = c(rep("M", 9), rep("F", 6))
  )

  tbl_df <- tbl_df |> chr2factor()
  pop_df <- pop_df |> chr2factor()

  attr(tbl_df$aval, "label") <- "Analysis Value"

  # Get variable labels for information display in final HTML
  combined_labels <- c(get_lbls_robust(pop_df), get_lbls_robust(tbl_df))
  var_labels <- combined_labels[!duplicated(names(combined_labels))]

  st3_compute <- summtab_compute(
    tbl_df,
    pop_df,
    anl_vars = c("aval", "visit"),
    group_vars = c("arm"),
    row_vars = c("param"),
    pop_flag_vars = NULL,
    subjid_var = "subj",
    stats_functions = funcs_list,
    stats_formats = fmts_list,
    stats_labels = labels_vector,
    stats_replace = rep_list,
    total = TRUE,
    total_group_val = "All",
    drop_na = FALSE,
    drop_empty_rows = FALSE,
    drop_empty_cols = FALSE,
    show_category_n = TRUE,
    denom = "N",
    aggregate_func_name = NULL
  )

  st3_html <- summtab_html_table(st3_compute, var_labels)

  test_that(vdoc[["add_spec"]](
    "expanded population groups, multiple rows per subject - cross-over summary table",
    c(specs$summary_table$expanded_pop_groups,
      specs$summary_table$numerical_summary,
      specs$summary_table$categorical_summary,
      specs$summary_table$total_pop_group,
      specs$summary_table$denominator)
  ), {
    expect_snapshot(st3_compute)
    expect_snapshot(st3_html)
  })

})

local({
  # Population flag summary table example

  adsl <- pharmaverseadam::adsl |>
    dplyr::filter(.data[["SITEID"]] == "703") |>
    dplyr::mutate(ENRLFL = "Y",
                  TRTFL = ifelse(is.na(TRTSDT), "N", "Y"),
                  RANDFL = ifelse(is.na(RANDDT), "N", "Y"),
                  DISCFL = ifelse(EOSSTT == "DISCONTINUED", "Y", "N")) |>
    chr2factor()

  pop_df <- process_pop_flag_vars(adsl, c("ENRLFL", "RANDFL", "TRTFL", "DISCFL"))

  # Get variable labels for information display in final HTML
  var_labels <- get_lbls_robust(pop_df)

  st4_compute <- summtab_compute(
    pop_df,
    pop_df,
    anl_vars = c("SAFFL", "SEX", "AGE", "SUBJID"),
    group_vars = ".pop_group",
    row_vars = NULL,
    pop_flag_vars = c("ENRLFL", "RANDFL", "TRTFL", "DISCFL"),
    subjid_var = "USUBJID",
    stats_functions = funcs_list,
    stats_formats = fmts_list,
    stats_labels = labels_vector,
    stats_replace = rep_list,
    total = FALSE,
    drop_na = TRUE,
    drop_empty_rows = FALSE,
    drop_empty_cols = FALSE,
    show_category_n = FALSE,
    denom = "N",
    aggregate_func_name = NULL
  )

  st4_html <- summtab_html_table(st4_compute, var_labels)

  test_that(vdoc[["add_spec"]](
    "population flag summary table",
    c(specs$summary_table$population_flag_vars,
      specs$summary_table$numerical_summary,
      specs$summary_table$categorical_summary,
      specs$summary_table$denominator)
  ), {
    expect_snapshot(st4_compute)
    expect_snapshot(st4_html)
  })

})

local({
  # Test that errors and warnings from stats functions return NaN values

  analysis_df <- data.frame(
    SUBJID = as.character(10001:10010),
    AGE = rep(25, 10)
  )

  stats_functions <- list(
    mean = mean,
    meanci = \(x) if (length(x) > 1L) stats::t.test(x, conf.level = 0.95)$conf.int else rep(NA_real_, 2L),
    medianci = \(x) {
      if (length(x) > 1L) stats::wilcox.test(x,
                                             exact = FALSE,
                                             conf.int = TRUE,
                                             conf.level = 0.95)$conf.int else rep(NA_real_, 2L)
    }
  )

  results <- summtab_calc_stats(
    analysis_df,
    subjid_var = "SUBJID",
    anl_var = "AGE",
    stats_functions = stats_functions,
    stats_func_result_count = c(mean = 1, meanci = 2, medianci = 2),
    aggregate_func_name = NULL,
    denom = "N"
  )

  test_that(vdoc[["add_spec"]](
    "errors and warnings from stats functions return NaN values along with error/warning message",
    c(specs$summary_table$stats_func_err_val,
      specs$summary_table$stats_func_err_msg)
  ), {
    expect_equal(results[[1]][["mean"]], 25)
    expect_equal(results[[1]][["meanci.1"]], NaN)
    expect_equal(results[[1]][["meanci.2"]], NaN)
    expect_match(results[[1]][["meanci.message"]], "^Error:")
    expect_equal(results[[1]][["medianci.1"]], NaN)
    expect_equal(results[[1]][["medianci.2"]], NaN)
    expect_match(results[[1]][["medianci.message"]], "^Warning:")
  })
})

local({
  # Test formatting and replacement functionality

  analysis_df <- data.frame(
    ARM = c("A", "B", "C", "D"),
    n = c(10, 10, 10, NA),
    n.message = rep(NA_character_, 4),
    mean = c(12.3, 23.4, 34.5, NA_real_),
    mean.message = rep(NA_character_, 4),
    sd = c(1.2, 2.3, NA_real_, NA_real_),
    sd.message = rep(NA_character_, 4),
    meanci.1 = c(0.2, 1.3, NA_real_, NaN),
    meanci.2 = c(2.2, 3.3, NA_real_, NaN),
    meanci.message = c(NA_character_, NA_character_, NA_character_, "Error: tester"),
    geomean = c(12.3, 23.4, NA_real_, NaN),
    geomean.message = c(NA_character_, NA_character_, "Info: tester", NA_character_),
    min = c(0.1, 1.2, 2.3, NA_real_),
    min.message = rep(NA_character_, 4),
    max = c(2.3, 3.4, 4.5, NA_real_),
    max.message = rep(NA_character_, 4),
    subjid = rep(NA_character_, 4),
    anl_var = rep("AGE", 4)
  )

  formatted_df <- summtab_format_stats(
    analysis_df,
    stats_fmts = fmts_list,
    replace = rep_list,
    stats_element_names = c("n", "mean", "sd", "meanci.1", "meanci.2", "geomean", "min", "max")
  )

  expected_df <- data.frame(
    ARM = c("A", "B", "C", "D"),
    subjid = rep(NA_character_, 4),
    anl_var = rep("AGE", 4),
    n = c("10", "10", "10", "0"),
    meansd = c("12.3 (1.2)", "23.4 (2.3)",
               paste0("34.5 (", SUMMTAB$VAL$EM_DASH, ")"),
               SUMMTAB$VAL$EM_DASH),
    meanci = c("(0.20, 2.20)", "(1.30, 3.30)", SUMMTAB$VAL$EM_DASH,
               paste0("NE", SUMMTAB$VAL$SPECIAL_CHAR, "Not Estimable", SUMMTAB$VAL$SPECIAL_CHAR, "Error: tester")),
    geomean = c("12.3", "23.4",
                paste0(SUMMTAB$VAL$EM_DASH, SUMMTAB$VAL$SPECIAL_CHAR, "Info: tester"),
                paste0("NE", SUMMTAB$VAL$SPECIAL_CHAR, "Not Estimable")),
    minmax = c("0.1 - 2.3", "1.2 - 3.4", "2.3 - 4.5", SUMMTAB$VAL$EM_DASH)
  )

  test_that(vdoc[["add_spec"]](
    "combine and format calculated statistics using provided templates",
    c(specs$summary_table$stats_format,
      specs$summary_table$stats_replace)
  ), {
    expect_equal(formatted_df, expected_df)
  })
})


# App tests ----

local({
  skip_if_not_running_shiny_tests()

  tns <- tns_factory("mod")

  ID <- poc(
    INPUT = poc(
      ANL_VARS = tns(SUMMTAB$ID$ANL_VARS, "val"),
      GROUP_VARS = tns(SUMMTAB$ID$GROUP_VARS, "val"),
      ROW_VARS = tns(SUMMTAB$ID$ROW_VARS, "val")
    ),
    OUTPUT = poc(
      TBL_OUTPUT = tns(SUMMTAB$ID$TBL_OUTPUT),
      ANL_VARS = tns(SUMMTAB$ID$ANL_VARS, "menu_cont"),
      GROUP_VARS = tns(SUMMTAB$ID$GROUP_VARS, "menu_cont"),
      ROW_VARS = tns(SUMMTAB$ID$ROW_VARS, "menu_cont")
    )
  )

  anl_var_choices <- c("AVAL", "CHG", "ATOXGR", "LBNRIND")
  grp_var_choices <- c("ARM", "SEX", "RACE", "ETHNIC")
  row_var_choices <- c("PARAM", "VISIT", "SEX", "RACE")

  anl_var_select <- c("AVAL", "ATOXGR")
  grp_var_select <- c("ARM", "SEX")
  row_var_select <- c("PARAM", "VISIT")

  root_app <- start_app_driver(rlang::quo(dv.tables::mock_app_summary_table(
    srv_defaults = list(stats_functions = !!funcs_list,
                        stats_formats = !!fmts_list,
                        stats_labels = !!labels_vector,
                        stats_replace = !!rep_list,
                        default_summarize_on = !!anl_var_select,
                        default_group_by = !!grp_var_select,
                        default_row_by = !!row_var_select,
                        choices_summarize_on = !!anl_var_choices,
                        choices_group_by = !!grp_var_choices,
                        choices_row_by = !!row_var_choices),
    ui_defaults = list(default_stats = c("n", "meansd"),
                       choices_stats = !!names(fmts_list))
  )))
  on.exit(if ("stop" %in% names(root_app)) root_app$stop())

  fail_if_app_not_started(root_app)

  app <- shinytest2::AppDriver$new(root_app$get_url())

  test_that(vdoc[["add_spec"]](
    "check summary table variable choices and defaults",
    c(specs$summary_table$analysis_var_defaults,
      specs$summary_table$analysis_var_choices,
      specs$summary_table$pop_group_var_defaults,
      specs$summary_table$pop_group_var_choices,
      specs$summary_table$row_group_var_defaults,
      specs$summary_table$row_group_var_choices)
  ), {
    anl_var_choices_html <- app$get_values(output = TRUE)[["output"]][[ID$OUTPUT$ANL_VARS]]$html
    grp_var_choices_html <- app$get_values(output = TRUE)[["output"]][[ID$OUTPUT$GROUP_VARS]]$html
    row_var_choices_html <- app$get_values(output = TRUE)[["output"]][[ID$OUTPUT$ROW_VARS]]$html

    expect_setequal(html_choice_values(anl_var_choices_html), anl_var_choices)
    expect_setequal(html_choice_values(grp_var_choices_html), grp_var_choices)
    expect_setequal(html_choice_values(row_var_choices_html), row_var_choices)

    expect_setequal(app$get_values(input = TRUE)[["input"]][[ID$INPUT$ANL_VARS]], anl_var_select)
    expect_setequal(app$get_values(input = TRUE)[["input"]][[ID$INPUT$GROUP_VARS]], grp_var_select)
    expect_setequal(app$get_values(input = TRUE)[["input"]][[ID$INPUT$ROW_VARS]], row_var_select)
  })

  test_that(vdoc[["add_spec"]](
    "a summary table is displayed",
    c(specs$summary_table$summary_table_display)
  ), {
    st_output_html <- app$get_values(output = TRUE)[["output"]][[ID$OUTPUT$TBL_OUTPUT]][["html"]]
    expect_snapshot(st_output_html)
  })

  test_that(vdoc[["add_spec"]](
    "cells can be clicked and the id of participants is returned",
    c(specs$summary_table$cell_click,
      specs$summary_table$jumping_feature)
  ), {
    id <- "01-709-1217"
    app$run_js("document.querySelector('#mod-table_output > div > table > tbody > tr:nth-child(13) > td:nth-child(9)').click();")
    app$wait_for_idle()
    app$run_js(sprintf("document.querySelector('[data-id=\"%s\"]').click()", id))
    app$wait_for_idle()
    returned_id <- shiny::isolate(app$get_values(export = TRUE)[["export"]][[tns("res")]][["subj_id"]]())
    expect_equal(returned_id, id)
  })

  app$stop()
})
