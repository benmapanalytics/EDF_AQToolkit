library(data.table)

# Read in entire population file
pop <- fread("BenMAP_Population_Input/popgrid/USA_CT_popgrid.csv")

# Age
dat <- fread("BenMAP_Population_Input/BENMAPDB/AGERANGES.csv")
setnames(dat, c("id", "popid", "cat", "low", "high"))
for (c in dat$cat)
  pop[AgeRange == c, AGERANGEID := dat[cat == c, "id"]]

# Ethnicity
dat <- fread("BenMAP_Population_Input/BENMAPDB/ETHNICITY.csv")
setnames(dat, c("id", "cat"))
for (c in dat$cat)
  pop[Ethnicity == c, ETHNICITYID := dat[cat == c, "id"]]

# Race
dat <- fread("BenMAP_Population_Input/BENMAPDB/RACES.csv")
setnames(dat, c("id", "cat"))
for (c in dat$cat)
  pop[Race == c, RACEID := dat[cat == c, "id"]]

# Gender
dat <- fread("BenMAP_Population_Input/BENMAPDB/GENDERS.csv")
setnames(dat, c("id", "cat"))
for (c in dat$cat)
  pop[Gender == c, GENDERID := dat[cat == c, "id"]]


# Define population dataset (insert into DB table POPULATIONDATASETS)
# Population dataset definition
pop_dataset <- 
  data.table(POPULATIONDATASETID = 104, # Key for cross-reference, don't overlap with others
             SETUPID = 1, # United States
             POPULATIONDATASETNAME = "United States 2020 - Census Tract by age",
             POPULATIONCONFIGURATIONID = 1, # United States
             GRIDDEFINITIONID = 33, # US Census tracts (2010 shapes)
             APPLYGROWTH = 0,
             LOCKED = "F")
fwrite(pop_dataset, "BenMAP_Population_Input/POPULATIONDATASET.csv")

# Define population dataset year (new row in table T_POPULATIONDATASETIDYEAR)
# POPULATIONDATASETID = 102
# YYEAR = 2020

# Define population entries (insert into DB table POPULATIONENTRIES)
# Pop by age
pop_age <-
  pop[, .(POPULATIONDATASETID = 104,
          RACEID = 5, # All
          GENDERID = 3, # All
          VVALUE = sum(Population),
          ETHNICITYID = 3 # All
          ), by = .(Column, Row, Year, AGERANGEID)]
setnames(pop_age, c("Column", "Row", "Year"), c("CCOLUMN", "ROW", "YYEAR"))
setcolorder(pop_age, c("POPULATIONDATASETID", "RACEID", "GENDERID",
                       "AGERANGEID", "CCOLUMN", "ROW", "YYEAR", "VVALUE",
                       "ETHNICITYID"))
fwrite(pop_age, "BenMAP_Population_Input/POPULATIONENTRIES.csv")

