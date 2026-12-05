ALTER TABLE food_logs ADD COLUMN meal_origin text CHECK (meal_origin IN ('restaurant','home'));
