# 3. combine clean demand data and merra2 data 
# May 4 2022

rm(list = ls())

library(tidyverse)
library(data.table)

setwd("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject")

# load climate weather data 
wdh_clim.dt <- readRDS("Sisi/MERRA2/wdh_clim.RDS")
# load demand data for east 15
demande15 <- readRDS("Sisi/demand15e_new.RDS")
wdh_clim_e15 <- wdh_clim.dt[sf == 'e.15'] # select only the east 15 BAs

DWe15 <- demande15 %>% 
  left_join(wdh_clim_e15, by = c("date_time", "sf_id" = "ID")) %>% 
  dplyr::select(sf_id, date_time, demand, date_time_ntz, year, month, day, yday, hour, 
                weekdaynum, trend, temp, hdh_18, cdh_18, climH, climC) %>% 
  mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                          format = "%Y-%m-%d")) %>% 
  filter(year != 2019)  # weather data till 2018 for now

DWe15 <- data.table(DWe15)
DWe15[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d", tz="")), 
                                        format = "%Y-%m-%d")]
summary(DWe15)          # did not remove NA values yet

DWe15_clim <- data.table(DWe15)
DWe15_clim <- DWe15_clim[year > 2015, ]
DWe15_clim[, trend1 := 1:length(date_time_ntz), by = "sf_id"]
DWe15_clim[, yhour := (yday-1)*24 + hour]

DWe15_clim <- DWe15_clim[complete.cases(DWe15_clim[, ])]   # remove 81 NAs from temp
summary(DWe15_clim)
saveRDS(DWe15_clim, "Sisi/MERRA2/DWe15_merra2.RDS")

##==============================
#### run the same for west IC ##
##==============================

# load climate weather data 
wdh_clim.dt <- readRDS("Sisi/MERRA2/wdh_clim.RDS")
# load demand data for east 15
demandw15 <- readRDS("Sisi/demand15w_new.RDS")
wdh_clim_w15 <- wdh_clim.dt[sf == 'w.15'] # select only the west 15 BAs

DWw15 <- demandw15 %>% 
  left_join(wdh_clim_w15, by = c("date_time", "sf_id" = "ID")) %>% 
  dplyr::select(sf_id, date_time, demand, date_time_ntz, year, month, day, yday, hour, 
                weekdaynum, trend, temp, hdh_18, cdh_18, climH, climC) %>% 
  mutate(datentz = format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d %H:%M:%S",tz="")), 
                          format = "%Y-%m-%d")) %>% 
  filter(year != 2019)  # weather data till 2018 for now

DWw15 <- data.table(DWw15)
DWw15[is.na(datentz), datentz := format(as.POSIXct(strptime(date_time_ntz,"%Y-%m-%d", tz="")), 
                                        format = "%Y-%m-%d")]
summary(DWw15)          # did not remove NA values yet

DWw15_clim <- data.table(DWw15)
DWw15_clim <- DWw15_clim[year > 2015, ]
DWw15_clim[, trend1 := 1:length(date_time_ntz), by = "sf_id"]
DWw15_clim[, yhour := (yday-1)*24 + hour]

DWw15_clim <- DWw15_clim[complete.cases(DWw15_clim[, ])]   # remove 109 NAs from temp
summary(DWw15_clim)
saveRDS(DWw15_clim, "Sisi/MERRA2/DWw15_merra2.RDS")



