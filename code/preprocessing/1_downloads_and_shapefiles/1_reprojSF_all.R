# Reproject merged 15 shape file to ERA5
# April 4, 2022
# Use Jimmy's merged shape files, reproject to era5 data extent/crs
# no need to run mergeBAs and matchIDs

setwd("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/Sisi/ERA5/")
rm(list = ls())

library(data.table)
library(tidyverse)
library(ncdf4) # package for netcdf manipulation
library(raster) # package for raster manipulation
library(rgdal) # package for geospatial analysis
library(ggplot2) # package for plotting


# read in BA shapefile
sf <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/Control_Areas.shp")
#remove HI and AK
sf <- sf[!sf$STATE %in% c("HI", "AK"), ]
#read in merged BA shapefile
sf_west15 <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/aggregated/west/west_15.shp")
sf_east15 <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/aggregated/east/east_15.shp")
sf_ercot <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/aggregated/ercot/ercot.shp")

#read in temp data from era-5
era5.brick <- brick("C:/Users/zhssk/Documents/UHM PhD/ERA-5 land/tempPrecLand2016_5_7.nc")
plot(era5.brick$X2016.05.07.00.00.00)
era5_new <- rotate(era5.brick)   # change extent from 0-360 to -180 - 180
# Rotate a Raster* object that has x coordinates (longitude) from 0 to 360, to standard coordinates between -180 and 180 degrees. Longitude between 0 and 360 is frequently used in global climate models.
plot(era5_new$X2016.05.07.00.00.00)

# check CRS and extent
proj4string(era5_new)
proj4string(sf)
proj4string(sf_west15)
proj4string(sf_east15)
proj4string(sf_ercot)
extent(era5_new)
extent(sf)
extent(sf_west15)
extent(sf_east15)
extent(sf_ercot)

#convert shapefile projection to match temp data
sf <- spTransform(sf, crs(era5_new)) #match CRS to temp data
sf@bbox <- matrix(c(-125, 24, -66, 50), ncol = 2) #extend extent to make sure we get all border cells
writeOGR(sf, "BA_SF", "Control_Areas_LCC", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok
sf <- readOGR("BA_SF/Control_Areas_LCC.shp")
fwrite(sf@data, "BA_SF/sf_meta.tsv", sep = "\t")
# do the same for east west and ercot
sf.e <- spTransform(sf_east15, crs(era5_new)) #match CRS to temp data
writeOGR(sf.e, "BA_SF/aggregated/east", "east_15", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok

sf.w <- spTransform(sf_west15, crs(era5_new)) #match CRS to temp data
writeOGR(sf.w, "BA_SF/aggregated/west", "west_15", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok

sf.er <- spTransform(sf_ercot, crs(era5_new)) #match CRS to temp data
writeOGR(sf.er, "BA_SF/aggregated/ercot", "ercot", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok

# crop global map to US only - match sf
era5_crop <- crop(era5_new, sf)
plot(era5_crop$X2016.05.07.00.00.00)
plot(sf, add=TRUE)
plot(sf.e, add = TRUE)
plot(sf.w, add = TRUE)
plot(sf.er, add = TRUE)
