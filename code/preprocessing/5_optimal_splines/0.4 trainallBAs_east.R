## 4. Load data and tune parameters for all BAs in east
# May 24, 2020
# Use the selected model from train_splines_v2.R and generalize to each BA
# run in kaholo  - select from tidyverse is not working
# update: removed outliers for 4 BAs and added data cleaning at the end - save as DWe15_clim12_new.RDS for reg_e15ba
# run the opt spline for the 4 BAs after removing the outliers
# should have removed the outlier before the training loop - time consuming, only run once
# will check outlier for the west first

rm(list = ls())

library(tidyverse)
library(lubridate)
library(data.table)
library(splines)
library(tseries)
library(effects)
library(foreach)
library(doParallel)

setwd("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject")
source("Sisi/functions.R")

# copy the code from train_splines_v2
DWe15_clim <- readRDS("Sisi/DWe15_clim12.RDS")
summary(DWe15_clim)
DWe15_clim <- data.table(DWe15_clim)

# loop for training all the eastern 15 BAs: returns optimal splines for each BA
# run in parallel loops
detectCores()
cl <- makeCluster(16)
registerDoParallel(cl)

optimal_sp <- matrix(NA, 15, 2)

results_sp <- foreach(i=1:15, .packages = c("data.table", "splines", "dplyr")) %dopar% {
  DW1_c <- DWe15_clim[sf_id == i, ]                      # select only one BA regoin
  DW1_new <- DW1_c %>% 
    filter(year > 2015) %>% 
    mutate(trend1 = 1:length(date_time_ntz)) %>% 
    mutate(yhour = (yday-1)*24 + hour)               
  DW1_new <- data.table(DW1_new)  
  DW1_rmna <- DW1_new[complete.cases(DW1_new[, ])] # remove NAs
  DW1_rmna[, trend:=trend-1]
  
  # tune the first parameter: hour of the day
  cv <- tune_new1(BAdata = DW1_rmna)
  cv_r <- data.table(data.frame(cv))
  cv_rmse_r <- cv_r[, list(X2,X5,X8)]
  avg_rmse_r <- data.frame(knots = cv_r[,1], avgcv = rowMeans(cv_rmse_r))
  hour_df <- as.numeric(avg_rmse_r[which.min(avg_rmse_r$avgcv),][1])
  
  # tune the second parameter
  cv <- tune_new2(hour_df = hour_df, BAdata = DW1_rmna)
  cv_r1 <- data.table(data.frame(cv))
  cv_rmse_r1 <- cv_r1[, list(X2,X5,X8)]
  avg_rmse_r1 <- data.frame(knots = cv_r1[,1], avgcv = rowMeans(cv_rmse_r1))
  yhour_df <- as.numeric(avg_rmse_r1[which.min(avg_rmse_r1$avgcv),][1])
  optimal_sp[i, ] <- c(hour_df, yhour_df)
}

# stop cluster
stopCluster(cl)

results_sp
# saveRDS(results_sp, "Sisi/splines_east_opt.RDS")

##================================================================================================
# remove outliers and run again for these BAs for opt splines (should have done at the beginning)
# clean up the data before removing outliers
DW_rmna <- list()
for (i in 1:15){
  DW1_c <- DWe15_clim[sf_id == i, ]                      # select only one BA regoin
  DW1_new <- DW1_c %>% 
    filter(year > 2015) %>% 
    mutate(trend1 = 1:length(date_time_ntz)) %>% 
    mutate(yhour = (yday-1)*24 + hour)               
  DW1_new <- data.table(DW1_new)  
  DW1_rmna <- DW1_new[complete.cases(DW1_new[, ])]       # remove NAs
  DW1_rmna[, trend:=trend-1]
  DW_rmna[[i]] <- DW1_rmna
}

## BA4
DW4_rmna <- DW_rmna[[4]] %>% filter(demand > 10000)   # remove outliers
DW4_rmna <- data.table(DW4_rmna)
# tune the first parameter: hour of the day
cv <- tune_new1(BAdata = DW4_rmna)
cv_r <- data.table(data.frame(cv))
cv_rmse_r <- cv_r[, list(X2,X5,X8)]
avg_rmse_r <- data.frame(knots = cv_r[,1], avgcv = rowMeans(cv_rmse_r))
hour_df <- as.numeric(avg_rmse_r[which.min(avg_rmse_r$avgcv),][1])
# tune the second parameter
cv <- tune_new2(hour_df = hour_df, BAdata = DW4_rmna)
cv_r1 <- data.table(data.frame(cv))
cv_rmse_r1 <- cv_r1[, list(X2,X5,X8)]
avg_rmse_r1 <- data.frame(knots = cv_r1[,1], avgcv = rowMeans(cv_rmse_r1))
yhour_df <- as.numeric(avg_rmse_r1[which.min(avg_rmse_r1$avgcv),][1])
optimal_sp4 <- c(hour_df, yhour_df)

##================================================================================
# BA8
DW8_rmna <- DW_rmna[[8]] %>% filter(demand > 10000)   # remove outliers
DW8_rmna <- data.table(DW8_rmna)
# tune the first parameter: hour of the day
cv <- tune_new1(BAdata = DW8_rmna)
cv_r <- data.table(data.frame(cv))
cv_rmse_r <- cv_r[, list(X2,X5,X8)]
avg_rmse_r <- data.frame(knots = cv_r[,1], avgcv = rowMeans(cv_rmse_r))
hour_df <- as.numeric(avg_rmse_r[which.min(avg_rmse_r$avgcv),][1])
# tune the second parameter
cv <- tune_new2(hour_df = hour_df, BAdata = DW8_rmna)
cv_r1 <- data.table(data.frame(cv))
cv_rmse_r1 <- cv_r1[, list(X2,X5,X8)]
avg_rmse_r1 <- data.frame(knots = cv_r1[,1], avgcv = rowMeans(cv_rmse_r1))
yhour_df <- as.numeric(avg_rmse_r1[which.min(avg_rmse_r1$avgcv),][1])
optimal_sp8 <- c(hour_df, yhour_df)

##=============================================================================

# BA9
DW9_rmna <- DW_rmna[[9]] %>% filter(demand > 1000)   # remove outliers
DW9_rmna <- data.table(DW9_rmna)
# tune the first parameter: hour of the day
cv <- tune_new1(BAdata = DW9_rmna)
cv_r <- data.table(data.frame(cv))
cv_rmse_r <- cv_r[, list(X2,X5,X8)]
avg_rmse_r <- data.frame(knots = cv_r[,1], avgcv = rowMeans(cv_rmse_r))
hour_df <- as.numeric(avg_rmse_r[which.min(avg_rmse_r$avgcv),][1])
# tune the second parameter
cv <- tune_new2(hour_df = hour_df, BAdata = DW9_rmna)
cv_r1 <- data.table(data.frame(cv))
cv_rmse_r1 <- cv_r1[, list(X2,X5,X8)]
avg_rmse_r1 <- data.frame(knots = cv_r1[,1], avgcv = rowMeans(cv_rmse_r1))
yhour_df <- as.numeric(avg_rmse_r1[which.min(avg_rmse_r1$avgcv),][1])
optimal_sp9 <- c(hour_df, yhour_df)

##===========================================================================
# BA13 (added later since the prediction for climate change is poor)
plot(DW_rmna[[13]]$demand)
DW13_rmna <- DW_rmna[[13]] %>% filter(trend1 < 14800 | trend1 > 14950) %>% 
  filter(trend1 < 21800 | trend1 > 22700) %>% 
  filter (trend1 < 23280 | trend1 > 23700) %>% 
  filter(demand > 4500) # remove outliers

plot(DW13_rmna$demand)
summary(DW13_rmna)
DW13_rmna <- data.table(DW13_rmna)
# tune the first parameter: hour of the day
cv <- tune_new1(BAdata = DW13_rmna)
cv_r <- data.table(data.frame(cv))
cv_rmse_r <- cv_r[, list(X2,X5,X8)]
avg_rmse_r <- data.frame(knots = cv_r[,1], avgcv = rowMeans(cv_rmse_r))
hour_df <- as.numeric(avg_rmse_r[which.min(avg_rmse_r$avgcv),][1])   #18
# tune the second parameter
cv <- tune_new2(hour_df = hour_df, BAdata = DW13_rmna)
cv_r1 <- data.table(data.frame(cv))
cv_rmse_r1 <- cv_r1[, list(X2,X5,X8)]
avg_rmse_r1 <- data.frame(knots = cv_r1[,1], avgcv = rowMeans(cv_rmse_r1))
yhour_df <- as.numeric(avg_rmse_r1[which.min(avg_rmse_r1$avgcv),][1])   # 4
optimal_sp13 <- c(hour_df, yhour_df)

##======================================================================
# BA14
DW14_rmna <- DW_rmna[[14]] %>% filter(demand > 2500)   # remove outliers
DW14_rmna <- data.table(DW14_rmna)
# tune the first parameter: hour of the day
cv <- tune_new1(BAdata = DW14_rmna)
cv_r <- data.table(data.frame(cv))
cv_rmse_r <- cv_r[, list(X2,X5,X8)]
avg_rmse_r <- data.frame(knots = cv_r[,1], avgcv = rowMeans(cv_rmse_r))
hour_df <- as.numeric(avg_rmse_r[which.min(avg_rmse_r$avgcv),][1])
# tune the second parameter
cv <- tune_new2(hour_df = hour_df, BAdata = DW14_rmna)
cv_r1 <- data.table(data.frame(cv))
cv_rmse_r1 <- cv_r1[, list(X2,X5,X8)]
avg_rmse_r1 <- data.frame(knots = cv_r1[,1], avgcv = rowMeans(cv_rmse_r1))
yhour_df <- as.numeric(avg_rmse_r1[which.min(avg_rmse_r1$avgcv),][1])
optimal_sp14 <- c(hour_df, yhour_df)

##============================================================================
# combine the filtered BAs to the rest of the BAs
DW_rmna_unlist <- rbindlist(DW_rmna)
DWremoved <- DW_rmna_unlist[sf_id != 4, ][sf_id != 8, ][sf_id != 9, ][sf_id != 14, ]
unique(DWremoved$sf_id)
DWe15_clim_new <- rbind(DWremoved, DW4_rmna, DW8_rmna, DW9_rmna, DW14_rmna)   # new dataset without outlier
setkey(DWe15_clim_new, sf_id)
saveRDS(DWe15_clim_new, "Sisi/DWe15_clim12_new.RDS")

# add ba13 after saved the above: still not working for prediction 2C
DWe15_clim_new <- readRDS("Sisi/DWe15_clim12_new.RDS")
removed <- DWe15_clim_new[sf_id != 13, ]
DWe15_clim_new <- rbind(removed, DW13_rmna)
setkey(DWe15_clim_new, sf_id)
saveRDS(DWe15_clim_new, "Sisi/DWe15_clim12_ba13.RDS")

##============================================================================
results_sp <- readRDS("Sisi/splines_east_opt.RDS") # read the old opt splines
# substitute the new opt splines
results_sp[[4]] <- optimal_sp4
results_sp[[8]] <- optimal_sp8
results_sp[[9]] <- optimal_sp9
results_sp[[14]] <- optimal_sp14

saveRDS(results_sp, "Sisi/splines_east_new.RDS")

