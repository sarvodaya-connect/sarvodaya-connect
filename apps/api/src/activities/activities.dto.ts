import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayUnique,
  IsArray,
  ValidateIf,
  IsIn,
  IsInt,
  IsISO8601,
  IsNumber,
  IsOptional,
  IsString,
  IsUUID,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';

import {
  ActivityCategory,
  ActivityDimension,
} from '../generated/prisma/enums.js';
import { MAX_YEARLY_AMOUNT } from '../societies/dto/society-record.dto.js';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

/** Empty optional text is stored as nothing. */
const trimOrUndefined = ({ value }: { value: unknown }) => {
  if (typeof value !== 'string') return value;
  const trimmed = value.trim();
  return trimmed ? trimmed : undefined;
};

export const ACTIVITY_DIMENSION_VALUES = [
  'SOCIAL',
  'ECONOMIC',
  'GOVERNANCE',
] as const;
export type ActivityDimensionValue = (typeof ACTIVITY_DIMENSION_VALUES)[number];

/** Largest count of people or households accepted for one activity. */
const MAX_PEOPLE = 100_000;

function OptionalCount() {
  return function (target: object, key: string) {
    IsOptional()(target, key);
    IsInt({ message: `${key} must be a whole number` })(target, key);
    Min(0)(target, key);
    Max(MAX_PEOPLE)(target, key);
  };
}

/** Sent by clients released before the catalogue (issue #275). */
const isLegacy = (dto: ActivityInputDto) => dto.catalogueRef === undefined;

/**
 * M09a–M09c: an activity the Society Officer sends to the SPC.
 *
 * Issue #275: new clients send `catalogueRef`. A catalogue reference supplies
 * the name and classification, and the description is optional; "OTHER"
 * needs a name and a description of at least 10 characters (checked by the
 * service). Installed clients send name, description, sector and dimension.
 */
export class ActivityInputDto {
  @IsInt() @Min(2000) @Max(2200) year!: number;

  @IsInt() @Min(1) @Max(12) month!: number;

  /**
   * Issue #277: made once per submit by the client. A second create with the
   * same id (a double tap, or a retry after a lost answer) returns the
   * activity already saved and notifies nobody again.
   */
  @IsOptional()
  @IsUUID()
  clientMutationId?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(1, { message: 'Choose the activity' })
  @MaxLength(10)
  catalogueRef?: string;

  @ValidateIf(
    (dto: ActivityInputDto) => isLegacy(dto) || dto.name !== undefined,
  )
  @Transform(trim)
  @IsString()
  @MinLength(3, { message: 'Enter the activity name' })
  @MaxLength(150)
  name?: string;

  @ValidateIf(
    (dto: ActivityInputDto) => isLegacy(dto) || dto.description !== undefined,
  )
  @Transform(trim)
  @IsString()
  @MaxLength(1000)
  description?: string;

  @ValidateIf(isLegacy)
  @Transform(trim)
  @IsString()
  @MinLength(2, { message: 'Choose the sector' })
  @MaxLength(100)
  sector?: string;

  @ValidateIf(isLegacy)
  @IsIn(ACTIVITY_DIMENSION_VALUES)
  dimension?: ActivityDimensionValue;

  @IsOptional()
  @Transform(trimOrUndefined)
  @IsString()
  @MaxLength(60)
  datesLabel?: string;

  /** Planning amount in LKR, not a payment. */
  @IsNumber(
    { allowNaN: false, allowInfinity: false, maxDecimalPlaces: 2 },
    { message: 'allocatedCost must be a number, for example 55000' },
  )
  @Min(0)
  @Max(MAX_YEARLY_AMOUNT)
  allocatedCost!: number;

  @OptionalCount() femaleParticipants?: number;
  @OptionalCount() maleParticipants?: number;
  @OptionalCount() youthParticipants?: number;
  @OptionalCount() householdsBenefited?: number;
  @OptionalCount() womenHeadedHouseholds?: number;

  @IsOptional()
  @Transform(trimOrUndefined)
  @IsString()
  @MaxLength(500)
  partners?: string;

  @IsOptional()
  @Transform(trimOrUndefined)
  @IsString()
  @MaxLength(500)
  resourcesNeeded?: string;

  @OptionalCount() volunteerHours?: number;
}

/**
 * SP07 / M51. Which lists are needed depends on the activity (issue #275),
 * so the service checks them: a catalogue activity only adds to what was
 * applied, Other needs one dimension and at least one category and SDG, and
 * older activities need at least one SDG.
 */
export class ApproveActivityDto {
  @IsOptional()
  @IsISO8601({ strict: true })
  reviewedVersion?: string;

  @IsOptional()
  @IsArray()
  @ArrayUnique()
  @IsIn(Object.values(ActivityDimension), { each: true })
  dimensions?: ActivityDimension[];

  @IsOptional()
  @IsArray()
  @ArrayUnique()
  @IsIn(Object.values(ActivityCategory), { each: true })
  categories?: ActivityCategory[];

  @IsOptional()
  @IsArray()
  @ArrayMaxSize(17)
  @ArrayUnique({ message: 'Choose each UN SDG only once' })
  @Type(() => Number)
  @IsInt({ each: true, message: 'Each UN SDG is a number from 1 to 17' })
  @Min(1, { each: true, message: 'Each UN SDG is a number from 1 to 17' })
  @Max(17, { each: true, message: 'Each UN SDG is a number from 1 to 17' })
  sdgs?: number[];
}

/** M51b: what the Society Officer should change. */
export class SendBackActivityDto {
  @IsOptional()
  @Transform(trimOrUndefined)
  @IsString()
  @MaxLength(500)
  comment?: string;
}
