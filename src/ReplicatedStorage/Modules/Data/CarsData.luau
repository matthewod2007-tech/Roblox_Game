--!strict
-- Data/CarsData.luau
-- Master car catalog for Pixel Drag Racer.

local CarsData = {}

CarsData.LIST = {
	{
		Id = "civic_92",
		Name = "Civic Hatch '92",
		Class = "D",
		Price = 0,
		BaseHP = 175,
		BaseWeight = 2350, -- lbs
		BaseGrip = 0.78,
		Redline = 7800,
		IdleRPM = 950,
		Style = "Hatch",
		Drivetrain = "FWD",
		DefaultColor = { 225, 55, 55 },
		Description = "Lightweight JDM hatchback. High-revving starter build with huge tuning potential.",
	},
	{
		Id = "skyline_95",
		Name = "Skyline GT-95",
		Class = "B",
		Price = 12000,
		BaseHP = 340,
		BaseWeight = 3150,
		BaseGrip = 0.96,
		Redline = 8200,
		IdleRPM = 900,
		Style = "Coupe",
		Drivetrain = "AWD",
		DefaultColor = { 45, 115, 235 },
		Description = "AWD twin-turbo legend. Launches brutally off the line with minimal wheelspin.",
	},
	{
		Id = "charger_70",
		Name = "Charger R/T '70",
		Class = "A",
		Price = 28000,
		BaseHP = 520,
		BaseWeight = 3550,
		BaseGrip = 0.88,
		Redline = 6800,
		IdleRPM = 800,
		Style = "Muscle",
		Drivetrain = "RWD",
		DefaultColor = { 240, 125, 25 },
		Description = "Classic American muscle. Massive low-end torque and thunderous launches.",
	},
	{
		Id = "apex_gt",
		Name = "Apex V10 GT",
		Class = "S",
		Price = 65000,
		BaseHP = 780,
		BaseWeight = 2850,
		BaseGrip = 1.08,
		Redline = 9000,
		IdleRPM = 1100,
		Style = "Supercar",
		Drivetrain = "AWD",
		DefaultColor = { 245, 205, 35 },
		Description = "Exotic mid-engine drag weapon. Screaming 9,000 RPM redline and razor-sharp aero.",
	},
}

function CarsData.FindById(carId: string): any?
	for _, car in ipairs(CarsData.LIST) do
		if car.Id == carId then
			return car
		end
	end
	return nil
end

function CarsData.GetById(carId: string): any
	return CarsData.FindById(carId) or CarsData.LIST[1]
end

return CarsData
