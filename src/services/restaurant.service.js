'use strict';

const restaurantModel = require('../models/restaurant.model');
const activityLogService = require('./activityLog.service');
const { LOG_SEVERITY } = require('../constants/status');

const toShortTime = (val, fallback) => {
  if (!val) return fallback;
  const str = String(val).trim();
  const match = str.match(/^(\d{1,2}):(\d{2})/);
  if (!match) return fallback;
  return `${match[1].padStart(2, '0')}:${match[2]}`;
};

const toSqlTime = (val, fallback) => `${toShortTime(val, fallback)}:00`;

const getPublicBrand = async () => {
  await restaurantModel.ensureRestaurantHourColumns();
  const row = await restaurantModel.findPublicBrand(1);
  return row || { Name: 'BBQ HUY BẢO', Logo: null, Description: null };
};

const getRestaurantInfo = async (actorUser) => {
  await restaurantModel.ensureRestaurantHourColumns();
  const restaurantId = actorUser?.restaurantId || 1;
  const row = await restaurantModel.findRestaurantById(restaurantId);
  if (row) {
    row.StartHour = toShortTime(row.BussinessStartHour, '17:00');
    row.EndHour = toShortTime(row.ClosingHour, '01:00');
    row.KitchenCloseHourShort = toShortTime(row.KitchenCloseHour, '23:00');
  }
  return row;
};

const updateRestaurantInfo = async (payload, actorUser) => {
  await restaurantModel.ensureRestaurantHourColumns();
  const restaurantId = actorUser?.restaurantId || 1;
  const current = await restaurantModel.findRestaurantRawById(restaurantId);
  if (!current) {
    throw Object.assign(new Error('Không tìm thấy thông tin nhà hàng.'), { statusCode: 404 });
  }

  const {
    name = current.Name,
    logo = current.Logo,
    description = current.Description,
    address = current.Address,
    phone = current.Phone,
    taxCode = current.TaxCode,
    bussinessStartHour,
    startHour,
    closingHour,
    endHour,
    kitchenCloseHour,
    vatRate = current.VATRate,
    serviceFeeRate = current.ServiceFeeRate,
  } = payload;

  const parsedVat = parseFloat(vatRate) || 0;
  const parsedServiceFee = parseFloat(serviceFeeRate) || 0;
  if (parsedVat < 0 || parsedVat > 100 || parsedServiceFee < 0 || parsedServiceFee > 100) {
    throw Object.assign(new Error('Thuế VAT và phí dịch vụ phải nằm trong khoảng 0 - 100%.'), { statusCode: 400 });
  }

  const finalStartHour = toSqlTime(startHour || bussinessStartHour || current.BussinessStartHour, '17:00');
  const finalClosingHour = toSqlTime(endHour || closingHour || current.ClosingHour, '01:00');
  const finalKitchenCloseHour = toSqlTime(kitchenCloseHour || current.KitchenCloseHour, '23:00');

  await restaurantModel.updateRestaurantConfig(restaurantId, {
    name: String(name).trim(),
    logo: logo ? String(logo).trim() : null,
    description: description ? String(description).trim() : null,
    address: String(address).trim(),
    phone: String(phone).trim(),
    taxCode: String(taxCode).trim(),
    bussinessStartHour: finalStartHour,
    closingHour: finalClosingHour,
    kitchenCloseHour: finalKitchenCloseHour,
    vatRate: parsedVat,
    serviceFeeRate: parsedServiceFee,
  });

  await activityLogService.logStaffAction(actorUser, {
    entityType: 'Restaurant',
    entityId: restaurantId,
    action: 'RESTAURANT_UPDATE',
    severity: LOG_SEVERITY.CRITICAL,
    description: `Cập nhật cấu hình nhà hàng "${String(name).trim()}" (VAT ${parsedVat}%, Phí PV ${parsedServiceFee}%, Giờ: ${finalStartHour.slice(0, 5)} - ${finalClosingHour.slice(0, 5)}).`,
    oldValue: {
      name: current.Name,
      address: current.Address,
      phone: current.Phone,
      vatRate: Number(current.VATRate),
      serviceFeeRate: Number(current.ServiceFeeRate),
      startHour: current.BussinessStartHour,
      closingHour: current.ClosingHour,
      kitchenCloseHour: current.KitchenCloseHour,
    },
    newValue: {
      name,
      address,
      phone,
      vatRate: parsedVat,
      serviceFeeRate: parsedServiceFee,
      startHour: finalStartHour,
      closingHour: finalClosingHour,
      kitchenCloseHour: finalKitchenCloseHour,
    },
  });

  return { restaurantId };
};

module.exports = {
  getPublicBrand,
  getRestaurantInfo,
  updateRestaurantInfo,
};
