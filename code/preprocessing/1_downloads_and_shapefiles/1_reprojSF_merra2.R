# May 2 2022
# Reproject merged 15 shape file to MERRA2
# May 2, 2022
# Use Jimmy's merged shape files, reproject to merra2 data extent/crs
# no need to run mergeBAs and matchIDs



rm(list = ls())

library(data.table)
library(tidyverse)
library(ncdf4) # package for netcdf manipulation
library(raster) # package for raster manipulation
library(rgdal) # package for geospatial analysis
library(ggplot2) # package for plotting

setwd("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/Sisi/MERRA2/")

# read in BA shapefile
sf <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/Control_Areas.shp")
#remove HI and AK
sf <- sf[!sf$STATE %in% c("HI", "AK"), ]
#read in merged BA shapefile
sf_west15 <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/aggregated/west/west_15.shp")
sf_east15 <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/aggregated/east/east_15.shp")
sf_ercot <- readOGR("C:/Users/zhssk/Documents/UHM PhD/ElectricityProject/BA_SF/aggregated/ercot/ercot.shp")

#read in temp data from merra2
merra2.brick <- brick("MERRA2_400.inst1_2d_asm_Nx.20160101.nc4.nc4", varname = 'T2M')
plot(merra2.brick$X0)

# check CRS and extent
proj4string(merra2.brick)
proj4string(sf)
proj4string(sf_west15)
proj4string(sf_east15)
proj4string(sf_ercot)
extent(merra2.brick)
extent(sf)
extent(sf_west15)
extent(sf_east15)
extent(sf_ercot)

#convert shapefile projection to match temp data
sf <- spTransform(sf, crs(merra2.brick)) #match CRS to temp data
sf@bbox <- matrix(c(-173, -8, -47, 91), ncol = 2) #extend extent to make sure we get all border cells
writeOGR(sf, "BA_SF", "Control_Areas_LCC", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok
sf <- readOGR("BA_SF/Control_Areas_LCC.shp")
fwrite(sf@data, "BA_SF/sf_meta.tsv", sep = "\t")
# do the same for east west and ercot
sf.e <- spTransform(sf_east15, crs(merra2.brick)) #match CRS to temp data
writeOGR(sf.e, "BA_SF/aggregated/east", "east_15", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok

sf.w <- spTransform(sf_west15, crs(merra2.brick)) #match CRS to temp data
writeOGR(sf.w, "BA_SF/aggregated/west", "west_15", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok

sf.er <- spTransform(sf_ercot, crs(merra2.brick)) #match CRS to temp data
writeOGR(sf.er, "BA_SF/aggregated/ercot", "ercot", driver = "ESRI Shapefile") #this gives warnings on the data but not used so I think it's ok

# crop global map to US only - match sf
merra2_crop <- crop(merra2.brick, sf)
plot(merra2_crop$X0)
plot(sf, add=TRUE)
plot(sf.e, add = TRUE)
plot(sf.w, add = TRUE)
plot(sf.er, add = TRUE)
