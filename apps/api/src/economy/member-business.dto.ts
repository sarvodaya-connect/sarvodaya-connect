import { Transform } from 'class-transformer';
import {
  ArrayMaxSize,
  ArrayUnique,
  IsArray,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';

import { NIC_PATTERN } from '../identity/nic-vault.service.js';
import {
  BUSINESS_STATUSES,
  ECONOMY_INDUSTRIES,
  ECONOMY_PRODUCT_CODES,
  type BusinessStatusValue,
  type EconomyIndustry,
} from './economy.catalogue.js';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

/** Empty optional text is stored as nothing. */
const trimOrNull = ({ value }: { value: unknown }) => {
  if (typeof value !== 'string') return value;
  const trimmed = value.trim();
  return trimmed ? trimmed : null;
};

/** NICs are compared and stored in capitals, without spaces. */
const nic = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.replace(/\s+/g, '').toUpperCase() : value;

const MAX_VERSION = 2_147_483_647;

/** Issue #274: POST /societies/:id/member-businesses */
export class MemberBusinessInputDto {
  @Transform(trim)
  @IsString()
  @MinLength(2, { message: 'Enter the business name' })
  @MaxLength(150)
  name!: string;

  @Transform(trim)
  @IsString()
  @MinLength(2, { message: "Enter the member's name" })
  @MaxLength(150)
  memberName!: string;

  @Transform(nic)
  @IsString()
  @Matches(NIC_PATTERN, {
    message: "Enter the member's NIC: 9 digits and V or X, or 12 digits",
  })
  memberNic!: string;

  @IsIn(ECONOMY_INDUSTRIES, { message: 'Choose an industry from the list' })
  industry!: EconomyIndustry;

  /** Required when the industry is OTHER. */
  @IsOptional()
  @Transform(trimOrNull)
  @IsString()
  @MaxLength(150)
  otherIndustry?: string | null;

  @IsOptional()
  @IsArray()
  @ArrayUnique()
  @ArrayMaxSize(20)
  @IsIn(ECONOMY_PRODUCT_CODES, {
    each: true,
    message: 'Choose products or items from the list',
  })
  products?: string[];

  /** Required when OTHER is one of the products. */
  @IsOptional()
  @Transform(trimOrNull)
  @IsString()
  @MaxLength(150)
  otherProduct?: string | null;

  @IsOptional()
  @Transform(trimOrNull)
  @IsString()
  @MaxLength(500)
  description?: string | null;

  @IsOptional()
  @IsIn(BUSINESS_STATUSES)
  status?: BusinessStatusValue;
}

/** PATCH /member-businesses/:id. Only the fields sent change. */
export class MemberBusinessUpdateDto {
  @IsInt() @Min(1) @Max(MAX_VERSION) version!: number;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(2, { message: 'Enter the business name' })
  @MaxLength(150)
  name?: string;

  @IsOptional()
  @Transform(trim)
  @IsString()
  @MinLength(2, { message: "Enter the member's name" })
  @MaxLength(150)
  memberName?: string;

  /** Sent only to replace the NIC; the saved one is never sent back. */
  @IsOptional()
  @Transform(nic)
  @IsString()
  @Matches(NIC_PATTERN, {
    message: "Enter the member's NIC: 9 digits and V or X, or 12 digits",
  })
  memberNic?: string;

  @IsOptional()
  @IsIn(ECONOMY_INDUSTRIES, { message: 'Choose an industry from the list' })
  industry?: EconomyIndustry;

  @IsOptional()
  @Transform(trimOrNull)
  @IsString()
  @MaxLength(150)
  otherIndustry?: string | null;

  @IsOptional()
  @IsArray()
  @ArrayUnique()
  @ArrayMaxSize(20)
  @IsIn(ECONOMY_PRODUCT_CODES, {
    each: true,
    message: 'Choose products or items from the list',
  })
  products?: string[];

  @IsOptional()
  @Transform(trimOrNull)
  @IsString()
  @MaxLength(150)
  otherProduct?: string | null;

  @IsOptional()
  @Transform(trimOrNull)
  @IsString()
  @MaxLength(500)
  description?: string | null;

  @IsOptional()
  @IsIn(BUSINESS_STATUSES)
  status?: BusinessStatusValue;
}
