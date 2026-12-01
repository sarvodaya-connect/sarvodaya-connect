import { applyDecorators } from '@nestjs/common';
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

/*
 * Each field's rules, written once and used by both the add and the edit
 * request. `optional` is true for edits, where only the fields sent change.
 */
const maybe = (optional: boolean) => (optional ? [IsOptional()] : []);

const Name = (message: string, optional = false) =>
  applyDecorators(
    ...maybe(optional),
    Transform(trim),
    IsString(),
    MinLength(2, { message }),
    MaxLength(150),
  );

const MemberNic = (optional = false) =>
  applyDecorators(
    ...maybe(optional),
    Transform(nic),
    IsString(),
    Matches(NIC_PATTERN, {
      message: "Enter the member's NIC: 9 digits and V or X, or 12 digits",
    }),
  );

const Industry = (optional = false) =>
  applyDecorators(
    ...maybe(optional),
    IsIn(ECONOMY_INDUSTRIES, { message: 'Choose an industry from the list' }),
  );

/** Optional text, stored as nothing when empty. */
const OptionalText = (max: number) =>
  applyDecorators(
    IsOptional(),
    Transform(trimOrNull),
    IsString(),
    MaxLength(max),
  );

const Products = () =>
  applyDecorators(
    IsOptional(),
    IsArray(),
    ArrayUnique(),
    ArrayMaxSize(20),
    IsIn(ECONOMY_PRODUCT_CODES, {
      each: true,
      message: 'Choose products or items from the list',
    }),
  );

const Status = () => applyDecorators(IsOptional(), IsIn(BUSINESS_STATUSES));

const BUSINESS_NAME = 'Enter the business name';
const MEMBER_NAME = "Enter the member's name";

/** Issue #274: POST /societies/:id/member-businesses */
export class MemberBusinessInputDto {
  @Name(BUSINESS_NAME) name!: string;

  @Name(MEMBER_NAME) memberName!: string;

  @MemberNic() memberNic!: string;

  @Industry() industry!: EconomyIndustry;

  /** Required when the industry is OTHER. */
  @OptionalText(150) otherIndustry?: string | null;

  @Products() products?: string[];

  /** Required when OTHER is one of the products. */
  @OptionalText(150) otherProduct?: string | null;

  @OptionalText(500) description?: string | null;

  @Status() status?: BusinessStatusValue;
}

/** PATCH /member-businesses/:id. Only the fields sent change. */
export class MemberBusinessUpdateDto {
  @IsInt() @Min(1) @Max(MAX_VERSION) version!: number;

  @Name(BUSINESS_NAME, true) name?: string;

  @Name(MEMBER_NAME, true) memberName?: string;

  /** Sent only to replace the NIC; the saved one is never sent back. */
  @MemberNic(true) memberNic?: string;

  @Industry(true) industry?: EconomyIndustry;

  @OptionalText(150) otherIndustry?: string | null;

  @Products() products?: string[];

  @OptionalText(150) otherProduct?: string | null;

  @OptionalText(500) description?: string | null;

  @Status() status?: BusinessStatusValue;
}
