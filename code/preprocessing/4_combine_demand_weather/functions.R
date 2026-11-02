# compute BIC for AR model objects of class 'dynlm'
BIC <- function(model) {
  
  ssr <- sum(model$residuals^2)
  t <- length(model$residuals)
  npar <- length(model$coef)
  
  return(
    round(c("p" = npar - 1,
            "BIC" = log(ssr/t) + npar * log(t)/t,
            "R2" = summary(model)$r.squared), 4)
  )
}

######################################
# function to calculate RMSE and R2 ##
######################################
RMSE_R2 <- function(model, testdata, train){
  p <- predict(model, testdata)
  res_p <- testdata$demand - p
  RMSE_p <- sqrt(mean(res_p^2))
  SSR_p <- sum(res_p^2)
  SST_p <- sum((testdata$demand - mean(train$demand))^2)
  R2_p <- 1 - SSR_p/SST_p 
  rmse_r2 <- c(RMSE_p, R2_p)
  return(rmse_r2)
}

RMSE_R2_log <- function(model, testdata, train){
  p <- predict(model, testdata)
  res_p <- log(testdata$demand) - p
  RMSE_p <- sqrt(mean(res_p^2))
  SSR_p <- sum(res_p^2)
  SST_p <- sum((log(testdata$demand) - mean(log(train$demand)))^2)
  R2_p <- 1 - SSR_p/SST_p
  rmse_r2 <- c(RMSE_p, R2_p)
  return(rmse_r2)
}

RMSE_R2_log_adj <- function(model, testdata, train){
  p <- predict(model, testdata)
  res_p <- log(testdata$demand) - p
  RMSE_p <- sqrt(mean(res_p^2))
  SSR_p <- sum(res_p^2)
  SST_p <- sum((log(testdata$demand) - mean(log(train$demand)))^2)
  R2_p <- 1 - SSR_p/SST_p
  R2_adj <- var(exp(p))/var(testdata$demand)    # adjust to compare with linear R2
  rmse_r2 <- c(RMSE_p, R2_p, R2_adj)
  return(rmse_r2)
}

RMSE_R2_std <- function(model, testdata, train){
  p <- predict(model, testdata)
  res_p <- testdata$std_logD - p
  RMSE_p <- sqrt(mean(res_p^2))
  SSR_p <- sum(res_p^2)
  SST_p <- sum((testdata$std_logD - mean(train$std_logD))^2)
  R2_p <- 1 - SSR_p/SST_p
  rmse_r2 <- c(RMSE_p, R2_p)
  return(rmse_r2)
}

RMSE_R2_log_v1 <- function(model, testdata){
  p <- predict(model, testdata)
  res_p <- log(testdata$demand) - p
  RMSE_p <- sqrt(mean(res_p^2))
  R <- cor(log(testdata$demand), p)   # diff way calc R2
  R2_p <- R^2
  rmse_r2 <- c(RMSE_p, R2_p)
  return(rmse_r2)
}

# modifiy the function for climate variable aggregation
calc.wdh.by.ID.clim <- function(ba.pop.dt, full.temp.dt){
  #pop.dt should be the population weights for all of the cells in BA i
  #full.temp.dt should be the full temperature history for all cells in US
  ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0] 
  setkey(ba.temp, date_time)
  
  wdh <- ba.temp[, list(temp = sum(value * w), hdh_18 = sum(hdh_18 * w), cdh_18 = sum(cdh_18 * w),
                        climH = sum(climH_H * w), climC = sum(climC_C * w)), 
                 by = list(sf, ID, date_time)]
  setkey(wdh, date_time)
  return(wdh)
}


##################################################
# function for parameter tuning train_splines.R ##
##################################################
tune_p1 <- function(yday_df=5, hdh_df=5, cdh_df=5){
  cv <- matrix(NA, 17, 15)
  for (k in 1:5){
    window_k <- DW1total[1:(window*k), ]
    train <- window_k[1:round(window*k*prop_t), ]
    valid <- window_k[round(window*k*prop_t+1):round(window*k), ]
    for (i in 4:20){
      fit2 <- lm(demand ~ (trend) + ns(hour, df = i)*ns(yday, df = yday_df)*factor(weekdaynum) +
                   ns(hdh_18, df = hdh_df) + ns(cdh_18, df = cdh_df), 
                 data = train)
      cv[(i-3), ((k-1)*3+1):(k*3)] <- c(i, RMSE_R2(fit2, valid, train))
    }
  }
  return(cv)
}

tune_p2 <- function(hour_df=5, hdh_df=5, cdh_df=5){
  cv <- matrix(NA, 17, 15)
  for (k in 1:5){
    window_k <- DW1total[1:(window*k), ]
    train <- window_k[1:round(window*k*prop_t), ]
    valid <- window_k[round(window*k*prop_t+1):round(window*k), ]
    for (i in 4:20){
      fit2 <- lm(demand ~ (trend) + ns(hour, df = hour_df)*ns(yday, df = i)*factor(weekdaynum) +
                   ns(hdh_18, df = hdh_df) + ns(cdh_18, df = cdh_df), 
                 data = train)
      cv[(i-3), ((k-1)*3+1):(k*3)] <- c(i, RMSE_R2(fit2, valid, train))
    }
  }
  return(cv)
}

tune_p3 <- function(hour_df=5, yday_df=5, cdh_df=5){
  cv <- matrix(NA, 17, 15)
  for (k in 1:5){
    window_k <- DW1total[1:(window*k), ]
    train <- window_k[1:round(window*k*prop_t), ]
    valid <- window_k[round(window*k*prop_t+1):round(window*k), ]
    for (i in 4:20){
      fit2 <- lm(demand ~ (trend) + ns(hour, df = hour_df)*ns(yday, df = yday_df)*factor(weekdaynum) +
                   ns(hdh_18, df = i) + ns(cdh_18, df = cdh_df), 
                 data = train)
      cv[(i-3), ((k-1)*3+1):(k*3)] <- c(i, RMSE_R2(fit2, valid, train))
    }
  }
  return(cv)
}

tune_p4 <- function(hour_df=5, yday_df=5, hdh_df=5){
  cv <- matrix(NA, 17, 15)
  for (k in 1:5){
    window_k <- DW1total[1:(window*k), ]
    train <- window_k[1:round(window*k*prop_t), ]
    valid <- window_k[round(window*k*prop_t+1):round(window*k), ]
    for (i in 4:20){
      fit2 <- lm(demand ~ (trend) + ns(hour, df = hour_df)*ns(yday, df = yday_df)*factor(weekdaynum) +
                   ns(hdh_18, df = hdh_df) + ns(cdh_18, df = i), 
                 data = train)
      cv[(i-3), ((k-1)*3+1):(k*3)] <- c(i, RMSE_R2(fit2, valid, train))
    }
  }
  return(cv)
}

#-------------------------------------------------------------------------
# new function for parameters tuning for new model file train_splines_v2.R
# use log(demand) rmse function and 3 fold - one fold per year
#-------------------------------------------------------------------------
tune_new1 <- function(BAdata, yhour_df=5){
  cv <- matrix(NA, 17, 9)
  for (k in 1:3){
    train <- BAdata[year!=(2015+k), ]
    valid <- BAdata[year==(2015+k), ]
    for (i in 4:20){
      fit <- lm(log(demand) ~ trend1 + ns(hour, df = i)*ns(yhour, df = yhour_df)*factor(weekdaynum) +
                   hdh_18 + climH + cdh_18 + climC, 
                 data = train)
      cv[(i-3), ((k-1)*3+1):(k*3)] <- c(i, RMSE_R2_log(fit, valid, train))
    }
  }
  return(cv)
}

tune_new2 <- function(hour_df=5, BAdata){
  cv <- matrix(NA, 17, 9)
  for (k in 1:3){
    train <- BAdata[year!=(2015+k), ]
    valid <- BAdata[year==(2015+k), ]
    for (i in 4:20){
      fit <- lm(log(demand) ~ trend1 + ns(hour, df = hour_df)*ns(yhour, df = i)*factor(weekdaynum) + 
                  hdh_18 + climH + cdh_18 + climC, 
                data = train)
      cv[(i-3), ((k-1)*3+1):(k*3)] <- c(i, RMSE_R2_log(fit, valid, train))
    }
  }
  return(cv)
}



#######################################################
###### function for clim_map.R script #################
#######################################################
# matching raster cells for electricity load prediction and flexible shares

raster.flex <- function(pop_temp, flex_ba, celln_ba){
  # matching raster cells for electricity load prediction and flexible shares for each hour
  # pop_temp: pop raster projected on temp 
  # flex_ba: dataset for selected ba and period - hourly per cell data
  # celln_ba: unique cell values for selected ba
  # returns rasterstack with 24 layers corresponding to 24 hours
  
  # setup the initial rasters
  yhat0_ba <- raster(pop_temp)
  yhat1_ba <- raster(pop_temp)
  s_ba <- raster(pop_temp)
  
  yhat0_ms <- raster(pop_temp)                                     # set an empty raster for stacking in the loop
  yhat1_ms <- raster(pop_temp)
  s_ms <- raster(pop_temp)
  for (hi in 0:23){
    flex_ba_h <- flex_ba[hour == hi, ]                             # for each hour, we will have a raster layer
    for (i in 1:length(celln_ba)){
      yhat0_ba[celln_ba[i]] <- as.matrix(flex_ba_h[i, 3])          # assign each cell with values
      yhat1_ba[celln_ba[i]] <- as.matrix(flex_ba_h[i, 4])  
      s_ba[celln_ba[i]] <- as.matrix(flex_ba_h[i, 5])  
    }
    yhat0_ms <- stack(yhat0_ms, yhat0_ba)                       # stack layers from each loop
    yhat1_ms <- stack(yhat1_ms, yhat1_ba)
    s_ms <- stack(s_ms, s_ba)
  }
  return(list(yhat0_ms, yhat1_ms, s_ms))
}

############################################
############ JJ's functions ################
############################################

extract.narr.at.cells <- function(narr.brick, cells){
  narr.values <- setDT(extract(narr.brick, cells, df = T))[, cell := as.integer(cells)][, ID := NULL] #note that ID here is jsut rowname from extract
  setkey(narr.values, cell)
  narr.values <- melt(narr.values, id.vars = c("cell"), variable.name = "date_time")
  narr.values[, date_time_f := as.POSIXct(round(fastPOSIXct(substring(date_time, 2), tz = "UTC"), "hours")), by = date_time]
  narr.values[, date_time := NULL]
  setnames(narr.values, "date_time_f", "date_time")
  return(narr.values)
}

interpolate.narr <- function(dt){
  #note that this modifies in place. Do not call dt <- interpolate.narr(dt)
  dt[, ID.cell := paste(ID, cell, sep = "."), by = list(ID, cell)]
  setkey(dt, ID.cell, date_time)
  
  #fill in NA values
  dt <- dt[CJ(unique(ID.cell), seq(min(date_time), max(date_time), by = "hour"))]
  dt[, `:=`(ID = NULL, cell = NULL)]
  dt[, c("ID", "cell") := tstrsplit(ID.cell, ".", fixed = T, type.convert = T), by = ID.cell]
  dt[, ID.cell := NULL]
  setkey(dt, ID, cell, date_time)
  
  #interpolate NAs with spline
  dt[, int.value := as.numeric(na.spline(ts(value))), by = list(ID, cell)]
  return(dt)
}

interpolate.narr.by.IDcell <- function(dt){
  #note this is designed to work only on dt that contains a single ID.cell
  setkey(dt, cell, date_time)
  
  #fill in NA values
  dt <- dt[CJ(unique(cell), seq(min(date_time), max(date_time), by = "hour"))]
  id <- dt[, unique(ID)]
  dt[, ID := id[!is.na(id)]]
  setkey(dt, ID, cell, date_time)
  
  #interpolate NAs with spline
  dt[, int.value := as.numeric(na.spline(ts(value))), by = list(ID, cell)]
  return(dt)
}


interpolate.narr.by.ID <- function(dt){
  #note this is designed to work only on dt that contains a single ID
  setkey(dt, cell, date_time)
  
  #fill in NA values
  dt <- dt[CJ(unique(cell), seq(min(date_time), max(date_time), by = "hour"))]
  id <- dt[, unique(ID)]
  dt[, ID := id[!is.na(id)]]
  setkey(dt, ID, cell, date_time)
  
  #interpolate NAs with spline
  dt[, value := as.numeric(na.spline(ts(value))), by = cell]
  
  #calc cdh and hdh
  dt[, value := value - 273.15]
  dt[, cdh_18 := pmax(value - 18, 0)]
  dt[, hdh_18 := pmax(18 - value, 0)]
  return(dt)
}

interpolate.narr.by.cell <- function(cell.dt){
  #fill in NA values
  cell.dt <- cell.dt[CJ(unique(cell), seq(min(date_time), max(date_time), by = "hour"))]
  setkey(cell.dt, cell, date_time)
  #interpolate missing with spline
  cell.dt[, value := as.numeric(na.spline(ts(value)))]
  #calc cdh and hdh
  cell.dt[, value := value - 273.15] #this is to convert from K (narr default) to C
  cell.dt[, cdh_18 := pmax(value - 18, 0)]
  cell.dt[, hdh_18 := pmax(18 - value, 0)]
  return(cell.dt)
}

calc.pop.weight <- function(sf, pop){
  #sf shoudl be a single shape file for one BA
  #pop should be the full population grid
  pop.dt <- setDT(extract(pop, sf, df = T, cellnumbers = T, weights = T, normalizeWeights = F))[, ID := sf$ID]
  pop.dt <- pop.dt[uspop10 > 0] #remove cells with zero population and zero weight
  pop.dt[, `:=`(ID = as.integer(ID, cell = as.integer(cell)))]
  pop.dt[, w.pop := uspop10 * weight] #this is the weighted population: number of people in cell * share of cell that is in sf. Assume that population is uniform over the cell
  pop.dt[, w := w.pop / sum(w.pop), by = ID]
  pop.dt[, `:=`(uspop10 = NULL, weight = NULL, w.pop = NULL)] #remove unused columns to save memory
  setkey(pop.dt, ID, cell)
  return(pop.dt)
}

calc.pop.dt <- function(sf.list, pop, ncl){
  #calc pop weight
  cl <- makeCluster(ncl)
  clusterEvalQ(cl, {
    library(data.table)
    library(raster)
  })
  pop.dt <- parLapplyLB(cl, sf.list, calc.pop.weight, pop = pop)
  stopCluster(cl)
  return(rbindlist(pop.dt))
}

calc.wdh.by.ID <- function(temp.dt, full.pop.dt){
  setkey(temp.dt, ID, cell, date_time)
  temp.dt[full.pop.dt, w := i.w]
  return(temp.dt[, list(cdh_18 = sum(cdh_18 * w), hdh_18 = sum(hdh_18 * w)), by = list(ID, date_time)])
}

calc.wdh.by.ID.v2 <- function(ba.pop.dt, full.temp.dt){
  #pop.dt should be the population weights for all of the cells in BA i
  #full.temp.dt should be the full temperature history for all cells in US
  ba.temp <- full.temp.dt[ba.pop.dt, nomatch = 0] ## mistake here! temp.dt doesn't exist!!!
  setkey(ba.temp, date_time)
  
  wdh <- ba.temp[, list(temp = sum(value * w), hdh_18 = sum(hdh_18 * w), cdh_18 = sum(cdh_18 * w)), by = list(sf, ID, date_time)]
  setkey(wdh, date_time)
  return(wdh)
}







