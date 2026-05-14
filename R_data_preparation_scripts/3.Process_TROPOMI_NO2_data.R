# Assign census tract exposures using 2019 TROPOMI NO2 annual mean gridded
# estimates. Use two methods for assigning to tracts:
# 1. For tracts containing one or more grid locations, average NO2 values
# 2. For tracts without grid locations, assign NO2 value from grid location
#    nearest to tract centroid.
# Output shapefile with census tract and NO2 value; and BenMAP compatible .csv
# files, one with NO2 and one with exposure set to zero.

library(data.table)
library(ncdf4)
library(sf)
library(sp)
library(reshape2)

# Open the netCDF file, extract gridded 2019 NO2, lat/lon, change to long format
# downloaded from https://zenodo.org/records/14646034
NO2_netCDF <- nc_open("TROPOMI_NO2_data/annual_mean_tropomi_lur_conus_surface_no2_2019.v1.01.nc")
no2_mat <- as.matrix(ncvar_get(NO2_netCDF, "surface_no2"))
rownames(no2_mat) <- ncvar_get(NO2_netCDF, "lon")
colnames(no2_mat) <- ncvar_get(NO2_netCDF, "lat")
no2_df <- melt(no2_mat)
names(no2_df) <- c("lon", "lat", "no2")
no2_df <- no2_df[which(!is.na(no2_df$no2)), ]
rm(no2_mat, NO2_netCDF)


# Merge NO2 with census tracts, convert CRS to match
tracts_sf <- st_make_valid(st_read("BenMAP_Tract_Shapefiles/US Census Tracts (from BenMAP).shp"))
# benmap_crs <- st_crs(tracts_sf)
no2_sf <- st_transform(st_as_sf(
  no2_df, coords = c("lon", "lat"), crs = 4326), crs = st_crs(tracts_sf))
# tracts_sf <- st_make_valid(st_transform(tracts_sf, crs = 4326))
tracts_sf$rowcol <- paste0(tracts_sf$ROW, "_", tracts_sf$COL)
tracts_dt <- as.data.table(st_drop_geometry(tracts_sf))

# for tracts with NO2 grid cell(s) inside, take average of NO2 levels
no2_sf_joined <- st_join(no2_sf, tracts_sf[, c("rowcol")])
no2_tract_grids <- st_drop_geometry(no2_sf_joined)
setDT(no2_tract_grids)
no2_tract <- no2_tract_grids[!is.na(rowcol), .(.N, no2 = mean(no2)), by = rowcol]
tracts_dt <- merge(tracts_dt, no2_tract, by = "rowcol", all.x = TRUE)

# for tracts without NO2 grid cells, find nearest no2 grid cell and
# match to tract centroid
# (this takes awhile to run)
tracts_wout_grid <- tracts_sf[which(tracts_sf$rowcol %in% 
                                      tracts_dt[is.na(no2)]$rowcol), ]
tracts_wout_grid_cent <- st_centroid(tracts_wout_grid)
min_dists <- sapply(1:nrow(tracts_wout_grid_cent), function(i) {
  which.min(spDistsN1(st_coordinates(no2_sf),
                      st_coordinates(tracts_wout_grid_cent[i,]), longlat = TRUE))
})
tracts_wout_grid$no2 <- no2_sf$no2[min_dists]

# combine and export tract no2
tracts_with_no2 <- rbind(tracts_dt[!is.na(no2), .(rowcol, ROW, COL, no2)],
                         st_drop_geometry(tracts_wout_grid)[, c("rowcol", "ROW", "COL", "no2")])
tracts_sf <- merge(tracts_sf, tracts_with_no2[, .(ROW, COL, no2)],
                   by = c("ROW", "COL"))

# save(tracts_with_no2, file = "tracts_no2.rds")
st_write(tracts_sf, dsn = "./BenMAP_Exposure_Input/NO2/", 
         layer = "NO2_tracts.shp",
         driver = "ESRI Shapefile", append = FALSE)

# Create inputs for BenMAP
NO2_BenMAP_Input <- data.table(Column = tracts_sf$COL,
                               Row = tracts_sf$ROW,
                               Metric = "D1HourMax",
                               `Seasonal Metric` = "",
                               `Annual Metric` = "Mean",
                               Values = tracts_sf$no2)
NO2_BenMAP_Input_zero <- copy(NO2_BenMAP_Input)
NO2_BenMAP_Input_zero[, Values := 0]
fwrite(NO2_BenMAP_Input, "BenMAP_Exposure_Input/NO2/TROPOMI_NO2_Annual2019_BenMAP_Input.csv", row.names = FALSE, scipen = 50)
fwrite(NO2_BenMAP_Input_zero, "BenMAP_Exposure_Input/NO2/TROPOMI_NO2_Annual2019_BenMAP_Input_zero.csv", row.names = FALSE, scipen = 50)
