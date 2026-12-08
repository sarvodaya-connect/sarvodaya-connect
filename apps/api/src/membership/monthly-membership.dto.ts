import { applyDecorators } from '@nestjs/common';
import { Transform } from 'class-transformer';
import {
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

/** A whole number of members, from 0 to 100,000. */
const MemberCount = () => applyDecorators(IsInt(), Min(0), Max(100_000));

/** Issue #273 (V6 M06mm): the four counts. The total is worked out from them. */
export class MembershipCountsDto {
  @MemberCount()
  male18Plus!: number;

  @MemberCount()
  female18Plus!: number;

  @MemberCount()
  maleUnder18!: number;

  @MemberCount()
  femaleUnder18!: number;

  /** Lets a retried request return the saved record instead of a second one. */
  @IsUUID()
  clientMutationId!: string;
}

export class MonthlySubmissionDto extends MembershipCountsDto {
  /** The reporting month as YYYY-MM. */
  @IsString()
  @Matches(/^\d{4}-(0[1-9]|1[0-2])$/, {
    message: 'month must be a month written as YYYY-MM',
  })
  month!: string;
}

/** M06mr: the corrected counts and why. */
export class MembershipCorrectionDto extends MembershipCountsDto {
  @Transform(trim)
  @IsString()
  // V6 M06mr: at least 10 characters.
  @MinLength(10)
  @MaxLength(500)
  reason!: string;
}

/** M06mrv: the SPC's decision. A comment is required to reject. */
export class CorrectionDecisionDto {
  @IsOptional()
  @Transform(trim)
  @IsString()
  @MaxLength(500)
  comment?: string;
}
