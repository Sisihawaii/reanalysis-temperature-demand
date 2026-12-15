# functions.R
# Shared utility functions for Chapter 3 publication analysis
# Source this file after 00_setup.R
# ============================================================

# --- Map helpers (07b_ba_map.R and 09_additional_figures.R; the callers load package sf) ---

# The archived polygons (SHAPE_FILES, set in 00_setup.R) are in lon/lat WGS84. For display they
# are projected to the Lambert Conformal Conic definition of the original NARR-matched
# shapefiles, so the maps look as in the original.
LCC_CRS <- paste0(
  'PROJCS["Lambert_Conformal_Conic",GEOGCS["GCS_WGS_1984",DATUM["D_unknown",',
  'SPHEROID["WGS84",6378137,298.257223563]],PRIMEM["Greenwich",0],',
  'UNIT["Degree",0.017453292519943295]],PROJECTION["Lambert_Conformal_Conic"],',
  'PARAMETER["standard_parallel_1",50],PARAMETER["standard_parallel_2",50],',
  'PARAMETER["latitude_of_origin",50],PARAMETER["central_meridian",-107],',
  'PARAMETER["false_easting",5632642.22547],PARAMETER["false_northing",4612545.65137],',
  'UNIT["Meter",1]]')
read_lcc <- function(path) {
  s <- sf::st_read(path, quiet = TRUE)
  s$ID <- as.integer(s$ID)                         # stored as text in the lon/lat .dbf; must index 1..15
  s <- suppressWarnings(sf::st_set_crs(s, 4326))   # file CRS is WGS84 lon/lat with an unnamed GEOGCS
  sf::st_transform(s, LCC_CRS)
}

# Geometry for display: the archived polygons are unions of fine population cells (1.5 million
# vertices in the East). Parts under 25 km2 (0.05% of the area) are dropped and the outlines
# simplified with a 1 km tolerance (0.002 in at print scale), which keeps a map at about 0.4 MB.
simplify_for_display <- function(s, min_km2 = 25, tol_m = 1000) {
  g <- lapply(sf::st_geometry(s), function(g) {
    p <- sf::st_cast(sf::st_sfc(g, crs = sf::st_crs(s)), "POLYGON")
    a <- as.numeric(sf::st_area(p)) / 1e6
    sf::st_union(p[a >= min_km2 | a == max(a)])[[1]]
  })
  sf::st_geometry(s) <- sf::st_sfc(g, crs = sf::st_crs(s))
  sf::st_simplify(s, dTolerance = tol_m, preserveTopology = TRUE)
}

# --- R-squared and RMSE calculation ---

# Out-of-sample RMSE and predictive R2 for log-demand models
# R2 = 1 - SS_res/SS_tot (predictive, not squared correlation)
RMSE_R2_log_v1 <- function(model, testdata) {
  actual <- log(testdata$demand)
  pred <- predict(model, testdata)
  residuals <- actual - pred
  RMSE_p <- sqrt(mean(residuals^2))
  SS_res <- sum(residuals^2)
  SS_tot <- sum((actual - mean(actual))^2)
  R2_p <- 1 - SS_res / SS_tot
  return(c(RMSE = RMSE_p, R2 = R2_p))
}

# In-sample adjusted R2 and RMSE for all BAs in a dataset
calc_insample_r2 <- function(demanddata, n_ba = 15) {
  # demanddata: data.table with sf_id, demand, and all model variables
  # Returns list of two data.frames: adjr2 and rmse, each with 3 columns
  #   (Baseline, Weather, Climate models)

  adjr2 <- matrix(NA, n_ba, 3)
  rmse  <- matrix(NA, n_ba, 3)

  for (i in 1:n_ba) {
    DW_i <- demanddata[sf_id == i, ]

    base_m    <- lm(BASELINE_FORMULA, data = DW_i)
    weather_m <- lm(WEATHER_FORMULA,  data = DW_i)
    clim_m    <- lm(CLIMATE_FORMULA,  data = DW_i)

    adjr2[i, ] <- c(summary(base_m)$adj.r.squared,
                     summary(weather_m)$adj.r.squared,
                     summary(clim_m)$adj.r.squared)

    rmse[i, ] <- c(sqrt(mean(resid(base_m)^2)),
                   sqrt(mean(resid(weather_m)^2)),
                   sqrt(mean(resid(clim_m)^2)))
  }

  adjr2 <- data.frame(adjr2)
  rmse  <- data.frame(rmse)
  colnames(adjr2) <- c("Baseline", "Weather", "Climate")
  colnames(rmse)  <- c("Baseline", "Weather", "Climate")

  return(list(adjr2 = adjr2, rmse = rmse))
}

# Cross-validated R2 and RMSE for one BA
cv_r2_one_ba <- function(ba_data, formula, years = 2016:2018) {
  # Leave-one-year-out cross-validation
  # Returns: vector of c(mean_train_R2, mean_test_RMSE, mean_test_R2)

  n_folds <- length(years)
  results <- matrix(NA, n_folds, 3)
  colnames(results) <- c("train_R2", "test_RMSE", "test_R2")

  for (k in seq_along(years)) {
    train <- ba_data[year != years[k], ]
    test  <- ba_data[year == years[k], ]

    fit <- lm(formula, data = train)

    results[k, "train_R2"] <- summary(fit)$r.squared

    cv_metrics <- RMSE_R2_log_v1(fit, test)
    results[k, "test_RMSE"] <- cv_metrics["RMSE"]
    results[k, "test_R2"]   <- cv_metrics["R2"]
  }

  return(colMeans(results))
}

# Cross-validated R2 for all BAs in a dataset
cv_r2_all_bas <- function(demanddata, n_ba = 15, years = 2016:2018) {
  # Returns a data.frame with n_ba rows and columns for each model's CV metrics

  weather_cv <- matrix(NA, n_ba, 3)
  climate_cv <- matrix(NA, n_ba, 3)
  colnames(weather_cv) <- c("train_R2", "test_RMSE", "test_R2")
  colnames(climate_cv) <- c("train_R2", "test_RMSE", "test_R2")

  for (i in 1:n_ba) {
    ba_data <- demanddata[sf_id == i, ]
    weather_cv[i, ] <- cv_r2_one_ba(ba_data, WEATHER_FORMULA, years)
    climate_cv[i, ] <- cv_r2_one_ba(ba_data, CLIMATE_FORMULA, years)
  }

  result <- data.frame(
    BA = 1:n_ba,
    weather_train_R2  = weather_cv[, "train_R2"],
    weather_test_RMSE = weather_cv[, "test_RMSE"],
    weather_test_R2   = weather_cv[, "test_R2"],
    climate_train_R2  = climate_cv[, "train_R2"],
    climate_test_RMSE = climate_cv[, "test_RMSE"],
    climate_test_R2   = climate_cv[, "test_R2"]
  )

  return(result)
}

# --- Diebold-Mariano Test ---

# Compute Diebold-Mariano test comparing two sets of forecast residuals
# Uses squared-error loss and Newey-West (Bartlett) HAC standard errors.
# The hourly loss differential is strongly autocorrelated (daily and weekly cycles), so
# the main test averages it within blocks (calendar weeks, see heldout_resid) and applies
# the Newey-West variance to the block means with bandwidth floor(4 (n/100)^(2/9)).
# Without blocks the hourly series is used, by default with bandwidth floor(n^(1/3)).
dm_test <- function(resid1, resid2, block = NULL, max_lag = NULL) {
  # resid1, resid2: vectors of forecast residuals (same length, in time order)
  # block: optional vector of block labels (same length) to average the loss within
  # max_lag: optional HAC bandwidth, in hours or blocks
  # Returns: list with test_stat, p_value, mean_loss_diff (hourly mean)

  d <- resid1^2 - resid2^2  # loss differential (squared error)
  d_hourly_mean <- mean(d)
  if (!is.null(block)) d <- as.numeric(tapply(d, factor(block, levels = unique(block)), mean))
  n <- length(d)
  d_bar <- mean(d)

  # Newey-West variance estimate
  if (is.null(max_lag)) max_lag <- if (is.null(block)) floor(n^(1/3)) else floor(4 * (n / 100)^(2/9))
  gamma_0 <- var(d) * (n - 1) / n

  gamma_sum <- 0
  for (j in 1:max_lag) {
    w_j <- 1 - j / (max_lag + 1)  # Bartlett kernel
    gamma_j <- sum((d[1:(n-j)] - d_bar) * (d[(1+j):n] - d_bar)) / n
    gamma_sum <- gamma_sum + 2 * w_j * gamma_j
  }

  var_d <- (gamma_0 + gamma_sum) / n

  if (var_d <= 0) {
    return(list(test_stat = NA, p_value = NA, mean_loss_diff = d_hourly_mean))
  }

  test_stat <- d_bar / sqrt(var_d)
  p_value <- 2 * pnorm(-abs(test_stat))  # two-sided

  return(list(
    test_stat = test_stat,
    p_value = p_value,
    mean_loss_diff = d_hourly_mean
  ))
}

# Held-out (leave-one-year-out) residuals for one BA, in time order, with the calendar
# week (days 1-7, 8-14, ... of the local year, so that no week spans two held-out years)
# and the local day of each hour
heldout_resid <- function(ba_data, formula, years = 2016:2018) {
  out <- lapply(years, function(yr) {
    test <- ba_data[year == yr]
    fit  <- lm(formula, data = ba_data[year != yr])
    data.table(resid = log(test$demand) - predict(fit, test),
               week = yr * 100 + (test$yday - 1) %/% 7, day = yr * 1000 + test$yday)
  })
  rbindlist(out)
}

# Run DM test comparing two datasets for one BA (weekly blocks unless block = "none")
dm_test_ba <- function(ba_data_1, ba_data_2, formula, years = 2016:2018, block = "week") {
  # Computes out-of-sample forecast errors for both datasets and runs DM test
  # ba_data_1: data for dataset 1 (e.g., ERA5)
  # ba_data_2: data for dataset 2 (e.g., NARR)
  # Returns DM test result (positive test_stat means dataset 2 is better)

  r_1 <- heldout_resid(ba_data_1, formula, years)
  r_2 <- heldout_resid(ba_data_2, formula, years)
  stopifnot(identical(r_1$week, r_2$week))   # both datasets cover identical hours

  return(dm_test(r_1$resid, r_2$resid, block = if (block == "none") NULL else r_1[[block]]))
}

# --- Local time ---

# Recompute the local-time columns of one BA from its UTC time stamps, with the definitions
# of the original preprocessing (code/preprocessing/2_demand/, 4_combine_demand_weather/):
# weekdaynum 1 = Monday ... 7 = Sunday, yhour = (yday - 1) * 24 + hour, trend = year - 2015,
# trend1 = running hour index. Rows outside 2016-2018 in local time are dropped.
set_local_time <- function(dt, ba, tz) {
  dt <- copy(dt)
  i  <- which(dt$sf_id == ba)
  lt <- as.POSIXlt(dt$date_time[i], tz = tz)
  vals <- list(
    date_time_ntz = format(dt$date_time[i], tz = tz, usetz = TRUE),
    datentz = format(dt$date_time[i], "%Y-%m-%d", tz = tz),
    tzname = rep(tz, length(i)),
    weekday = weekdays(as.Date(format(dt$date_time[i], "%Y-%m-%d", tz = tz))),
    year = lt$year + 1900, month = lt$mon + 1, day = lt$mday, yday = lt$yday + 1, hour = lt$hour,
    weekdaynum = ifelse(lt$wday == 0, 7, lt$wday), trend = lt$year + 1900 - 2015,
    yhour = lt$yday * 24 + lt$hour)
  for (col in intersect(names(vals), names(dt))) {
    if (is.factor(dt[[col]])) set(dt, j = col, value = as.character(dt[[col]]))
    set(dt, i, col, as(vals[[col]], class(dt[[col]])[1]))
  }
  dt <- dt[!(sf_id == ba & !year %in% 2016:2018)]
  if ("trend1" %in% names(dt)) dt[sf_id == ba, trend1 := as(frank(date_time), class(trend1))]
  dt[]
}

# --- Seasonal subsetting ---

# Get season label for a month
get_season <- function(month) {
  case_when(
    month %in% c(12, 1, 2)  ~ "Winter",
    month %in% c(3, 4, 5)   ~ "Spring",
    month %in% c(6, 7, 8)   ~ "Summer",
    month %in% c(9, 10, 11)  ~ "Fall"
  )
}

# Compute held-out RMSE by season for one BA (leave-one-year-out)
seasonal_r2 <- function(ba_data, formula, years = 2016:2018) {
  ba_data[, season := get_season(month)]
  seasons <- c("Winter", "Spring", "Summer", "Fall")

  # Get held-out predictions via leave-one-year-out CV
  held_out_pred <- rep(NA_real_, nrow(ba_data))
  for (yr in years) {
    train_idx <- ba_data$year != yr
    test_idx  <- ba_data$year == yr
    fit <- lm(formula, data = ba_data[train_idx, ])
    held_out_pred[test_idx] <- predict(fit, ba_data[test_idx, ])
  }
  actual <- log(ba_data$demand)
  held_out_resid <- actual - held_out_pred

  results <- data.frame(
    season = seasons,
    rmse   = NA_real_,
    n_obs  = NA_integer_,
    stringsAsFactors = FALSE
  )

  for (s in seq_along(seasons)) {
    idx <- ba_data$season == seasons[s]
    results$rmse[s] <- sqrt(mean(held_out_resid[idx]^2))
    results$n_obs[s] <- sum(idx)
  }

  return(results)
}

cat("Functions loaded successfully.\n")
