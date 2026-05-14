# Script to convert USALEEP data from 2010 to 2020 census tracts

library(data.table)
library(lubridate)
library(sf)
library(sp)
library(stringr)
library(readxl)

# Load BenMAP 2020 Tract Shapefile
benmap <- st_make_valid(st_read(dsn = "./BenMAP_Tract_Shapefiles/", layer = "US Census Tracts (from BenMAP)"))

# Load Census crosswalk
tract_crosswalk <- fread("Census_data/tract_crosswalk_2010_2020.txt")
tract_crosswalk[, overlap_area := AREALAND_PART + AREAWATER_PART]
tract_crosswalk[, GEOID_TRACT_10 := as.character(GEOID_TRACT_10)]
tract_crosswalk[, GEOID_TRACT_20_2 := str_pad(GEOID_TRACT_20, 11, "left", pad = "0")]
tract_crosswalk[, ROW := as.numeric(substr(GEOID_TRACT_20_2, 1, 5))]
tract_crosswalk[, COL := as.numeric(substr(GEOID_TRACT_20_2, 6, 11))]

# Load USALEEP data
# run for 'total' and 'respiratory' mortality
# total/all cause: BenMAP_Ready_USALEEP_AllCauseRates_2020.xlsx
# respiratory: BenMAP_Ready_USALEEP_RespiratoryRates_2020.xlsx
usaleep <- read_xlsx("USALEEP Mortality Rate Files/USALEEP Tract-Level Mortality Rates (2020)/BenMAP_Ready_USALEEP_AllCauseRates_2020.xlsx")
setDT(usaleep)
usaleep[, GEOID_TRACT_10 := paste0(Row, str_pad(Column, 6, "left", pad = "0"))]

usaleep_2010tract <-
  merge(tract_crosswalk[, .(GEOID_TRACT_10, overlap_area, ROW, COL)],
        usaleep, by = "GEOID_TRACT_10", all.x = TRUE, allow.cartesian = TRUE)
# remove tracts with missing exposure so weighted average weights sum to 1
usaleep_2010tract[!is.na(Value),
                    total_area2020 := sum(overlap_area), 
                  by = .(ROW, COL, Race, Gender, Ethnicity, `Start Age`, `End Age`, Type,
                         Endpoint, `Endpoint Group`)]
usaleep_2020tract <-
  usaleep_2010tract[!is.na(Value), 
                      .(Value = sum(overlap_area * Value / total_area2020),
                        check = sum(overlap_area / total_area2020)),
                      by = .(ROW, COL, Race, Gender, Ethnicity, `Start Age`, `End Age`, Type,
                             Endpoint, `Endpoint Group`)]
if (any(round(usaleep_2020tract$check, 10) != 1))
  stop("issue in area-weighted calculation")
usaleep_2020tract[, check := NULL]

# Fill missing tracts using nearest tract data
missing_tracts_idx <- which(!(paste0(benmap$ROW, benmap$COL) %in%
                            unique(paste0(usaleep_2020tract$ROW, usaleep_2020tract$COL))))
benmap_centroids <- st_centroid(benmap)
usaleeps_missing <- data.table()
for (i in missing_tracts_idx) {
  missing_tract <- benmap[i,]
  nearest_tract <- benmap[-missing_tracts_idx, ][
    which.min(spDistsN1(st_coordinates(benmap_centroids[-missing_tracts_idx, ]),
                        st_coordinates(st_centroid(benmap[i, ]), longlat = TRUE))),
    ]
  usaleeps_missing <- rbind(
    usaleeps_missing,
    usaleep_2020tract[ROW == nearest_tract$ROW & COL == nearest_tract$COL, 
                      .(ROW = missing_tract$ROW, COL = missing_tract$COL,
                        Race, Gender, Ethnicity, `Start Age`, `End Age`, Type, Value,
                        Endpoint, `Endpoint Group`)]
  )
}

# Verify 2020 tract-level data is similar to 2010
usaleep_2010tract[, round(mean(Value), 5), by = .(`Start Age`, `End Age`)]
usaleep_2020tract[, round(mean(Value), 5), by = .(`Start Age`, `End Age`)]

fwrite(rbind(usaleep_2020tract, usaleeps_missing)[
  , .(`Endpoint Group`, Endpoint, Race, Gender, Ethnicity, `Start Age`, 
      `End Age`, Type, Column = COL, Row = ROW, Value)], 
       file = "BenMAP_Baseline_Mortality_Input/USALEEP_Baseline_All_Cause_Mortality_Rate_Age_2020tracts.csv")
