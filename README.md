# EDF Air Quaity Toolkit - Health Impacts Analysis
#### BenMAP Analytics; April 2026

## Methodology

This file outlines data sources and preprocessing for input into BenMAP-CE for census tract level health impact analyses. There are several primary categories of data used in a health impact analysis. These include: population by age and location, baseline health incidence by age and location, baseline and control exposures for each pollutant of interest, and exposure response functions based on peer-reviewed epidemiological literature. Baseline incidence and exposure response functions used in the health impact analysis are all based on inputs previously selected and validated by US EPA. We describe additional processing required for this specific analysis, in particular to adapt a census tract level spatial scale.

### Scripts
A brief description of the scripts used to prepare data for this analysis are provided below:

0.BenMAP_tracts_popgrid.R\
- downloads data directly from US Census bureau aggregated to census tract
  combine all state information into single file

1.Aggregate_popgrid_by_age.R\
- aggregate population file into several age groups and prepare for input 
  into BenMAP using BenMAP database format

2.Process_EPHT_data.R\
- prepare CDC EPHT PM2.5 and O3 datasets for input into BenMAP\
- PM2.5 is downloaded as 2019 annual average from CDC EPHT\
- O3 is downloaded as 2019 daily data and average Apr-Oct exposure is calculated\
- exposures crosswalked from 2010 to 2020 census tracts

3.Process_TROPOMI_NO2_data.R\
- calculate annual average NO2 levels at each census tract and prepare for input into BenMAP

4.Create_City_Control_Exposures.R\
- identify census tracts in largest 498 US continental cities (https://catalog.data.gov/dataset/500-cities-city-boundaries) \
- define baseline and control exposures using median census tract exposure

5.Process_USALEEP_data.R\
- all cause and respiratory mortality rates are crosswalked from 2010 to 2020 census tracts

### Population data
Population data from 2020 US Census is downloaded and aggregated by age groups (e.g., 0, 1-4, 5-9, 10-14, etc.) for each census tract. Data is prepared for loading directly into BenMAP-CE's internal database, following specific data definitions. See /BENMAPDB/ for additional details. Scripts 0.BenMAP_tracts_popgrid.R and 1.Aggregate_popgrid_by_age.R are used to prepare data.

### Exposure data
Exposure data comes from two sources: CDC's National Environmental Public Health Tracking Network (EPHT; https://ephtracking.cdc.gov/download) for PM2.5 and Ozone; and a peer-reviewed NO2 model (DOI: 10.1021/acsestair.4c00153). All exposure data is tied to year 2019. EPHT data is converted to 2020 census tracts using US Census provided crosswalks (https://www.census.gov/geographies/reference-files/time-series/geo/relationship-files.2020.html). 
*Due to GitHub repository size limitations, the daily EPHT Ozone data is not saved here but available to download at EPHT's website.*

NO2 data (Nawaz, et. al., 2025) is gridded and assigned to census tracts by using tract shapefiles. Exposure is defined based on: 1) average of gridded NO2 values contained within tract boundaries; or 2) for tracts without grid locations, assigning the NO2 value from grid location nearest to tract centroid.
*Due to GitHub repository size limitations, the gridded NO2 data and Census tract shapefile are not saved here.*

#### Baseline and control exposures
Two analyses were performed using different control exposures. First, a nation-wide analysis considered control exposure defined at a theoretical minimum risk level (TMRL) where the exposure was set at a level assumed in absence of anthropgenic emission sources. TMRL's were set at 2.4ug/m^3 PM2.5, 29.1ppb O3, and 5ppb NO2, following the example of https://doi.org/10.3389/fpubh.2025.1636544. In a second, city-specific analysis, control exposure was defined as the median census tract exposure among census tracts within the city. This analysis is meant to resemble a 'peak-shaving' scenario where a hypothetical policy targets the tracts with highest exposure. As some census tracts fall within multiple city boundaries, this analysis was performed at the city level. 

### Incidence and prevalence data
USALEEP provides all-cause and respiratory mortality rates for most US census tracts. EPA commissioned a study to generate this for all tracts (see memo in /USALEEP Mortality Rate Files/). These rates are then crosswalked from 2010 to 2020 census tracts and loaded into BenMAP-CE for analysis. Incidence rates for other morbidities and prevalence data is preloaded into BenMAP-CE with details provided in the user manual (https://www.epa.gov/benmap/benmap-ce-manual-and-appendices). These incidence and prevalence data are often at county, state, or national level and may differ across age groups.

### Exposure-Response Functions
The majority of exposure response functions are defined by US EPA and preloaded into BenMAP-CE (https://www.epa.gov/benmap/benmap-ce-manual-and-appendices). An additional NO2 asthma health impact function (Burkart, et. al., 2025) was decided jointly with EDF based on recent meta-analysis of reviewed literature.


### References
Burkart, K., Wozniak, S., Anenberg, S., Pereda, A., Gilbertson, N., Ashbaugh, C., Goldberg, D., Hystad, P., Kerr, G.H., McLaughlin, S.A. and Mohegh, A., 2025. Global, regional and national estimates of the burden of childhood asthma attributable to NO2 exposure for 204 countries and territories from 1990 to 2023: a Global Burden of Disease study 2023. EClinicalMedicine, 90.

Nawaz, M.O., Goldberg, D.L., Kerr, G.H. and Anenberg, S.C., 2025. TROPOMI satellite data reshape no2 air pollution land-use regression modeling capabilities in the United States. ACS Es&t Air, 2(2), pp.187-200.