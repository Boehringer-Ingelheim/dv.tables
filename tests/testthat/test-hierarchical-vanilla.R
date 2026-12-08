test_that("Reimplementation of basic hierarchical count table matches original behavior" |>
  vdoc[["add_spec"]](c(specs$hierarchical_count_table$event_count)), {
  # NOTE: This test ignores the "event group" and the "time at risk" table variants

  drop_accidental_hierarchical_count_table_format_details <- function(t){
    # Main output table doesn't have to be a tibble
    t[["df"]] <- as.data.frame(t[["df"]])
    # Denominator table can be a plain data.frame too
    t[["meta"]][["denom_df"]] <- as.data.frame(t[["meta"]][["denom_df"]])
    # Rank column is a temporary help for table sorting, but it's unused after that
    t[["df"]][[paste0(EC$VAL$SPECIAL_CHAR, "rank")]] <- NULL
    # Hierarchy columns are factors, but matching their integer encoding is tricky and the HTML output only cares about 
    # the string content.
    for (h_var in hierarchy) t[["df"]][[h_var]] <- as.character(t[["df"]][[h_var]])
    
    return(t)
  }
    
  # fixed parameters
  event_list <- list()
  event_list[["subj"]] <- factor(c("1", "1", "1", "1", "2", "2", "2", "3"))
  event_list[["lvl1"]] <- factor(c("A1", "A1", "B1", "B1", "A1", "A1", "B1", "A1"))
  event_list[["lvl2"]] <- factor(c("A2", "B2", "B2", "A2", "A2", "B2", "B2", "A2"))
  event_df <- as.data.frame(event_list)
  
  pop_list <- list()
  pop_list[["subj"]] <- factor(c("1", "2", "3", "4"))
  pop_list[["group1"]] <- factor(c("GA", "GB", "GC", "GC"))
  pop_list[["group2"]] <- factor(c("GA1", "GB1", "GC1", "GC2"))
  pop_df <- as.data.frame(pop_list)
  
  subjid_var <- "subj"

  # variable parameters 
  hierarchy_choices <- list( c("lvl1"),  c("lvl2"),  c("lvl1", "lvl2"), c("lvl2", "lvl1") )
  group_var_choices <- list( c("group1"), c("group2"), c("group1", "group2"), c("group2", "group1") )
  total_choices <- list(FALSE, TRUE)
  min_percent_choices <- list(0, 25, 50, 100)
  remove_rows_under_min_percent_choices <- list(FALSE, TRUE)
  
  # all combinations of variable parameters
  parameters <- expand.grid(
    hierarchy = hierarchy_choices, 
    group_vars = group_var_choices,
    total = total_choices,
    min_percent = min_percent_choices,
    remove_rows_under_min_percent = remove_rows_under_min_percent_choices
  )
 
  # drop redundant combinations of parameters
  keep_combination <- (parameters[["remove_rows_under_min_percent"]] == TRUE) # keep all `remove_rows... == TRUE`
  keep_combination[[match(FALSE, remove_rows_mask)]] <- TRUE # keep a single `remove_rows... == FALSE` entry
  parameters <- parameters[keep_combination,] # filter out all but one `remove_rows... = FALSE`
  
  for(i_row in seq_len(nrow(parameters))){
    hierarchy <- parameters[["hierarchy"]][[i_row]]
    group_vars <- parameters[["group_vars"]][[i_row]]
    total <- parameters[["total"]][[i_row]]
    min_percent <- parameters[["min_percent"]][[i_row]]
    remove_rows_under_min_percent <- parameters[["remove_rows_under_min_percent"]][[i_row]]
    
    t1 <- local({
      t <- compute_events_table_original(
        event_df = event_df,
        pop_df = pop_df,
        hierarchy = hierarchy,
        group_vars = group_vars,
        subjid_var = subjid_var,
        total = total,
        min_percent = min_percent,
        remove_rows_under_min_percent = remove_rows_under_min_percent,
        # non-"vanilla" parameters
        pop_flag_vars = NULL, event_group_var = NULL, worst_event_group_vars = NULL,
        origin_date_var = NULL, censor_date_var = NULL, event_date_var = NULL, total_group_val = "Total", 
        event_group_total_val = NULL, compute_risk = FALSE, any_event_text = "Participants with any event"
      )
      t <- drop_accidental_hierarchical_count_table_format_details(t)
      return(t)
    })
    
    t2 <- local({
      t <- list(df = NULL, meta = NULL)
      t[["meta"]] <- compute_events_table_metadata_for_all_table_kinds(
        event_df = event_df,
        pop_df = pop_df,
        subjid_var = subjid_var,
        hierarchy = hierarchy, 
        group_vars = group_vars, 
        total = total,
        min_percent = min_percent,
        # non-"vanilla" parameters
        pop_flag_vars = NULL,
        event_group_var = NULL,
        worst_event_group_vars = NULL,
        event_group_total_val = NULL,
        compute_risk = FALSE
      )
      
      t[["df"]] <- compute_events_table_vanilla(
        event_df = event_df,
        pop_df = pop_df,
        subjid_var = subjid_var,
        hierarchy = hierarchy, 
        group_vars = group_vars,
        total = total,
        min_percent = min_percent,
        remove_rows_under_min_percent = remove_rows_under_min_percent
      )
      return(t)
    })
    
    testthat::expect_identical(t1, t2)
  }
})