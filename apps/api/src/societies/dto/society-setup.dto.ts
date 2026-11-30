import { Type } from 'class-transformer';
import {
  IsLatitude,
  IsLongitude,
  IsNumber,
  IsObject,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';

/** Issue #271: the S number the Society Officer typed during setup. */
export class SocietySetupVerifyDto {
  @IsString()
  @MinLength(1, { message: 'Enter the S number' })
  @MaxLength(40)
  societyCode!: string;
}

/** A location captured by the phone's GPS. */
export class CapturedLocationDto {
  // IsLatitude/IsLongitude also accept numeric strings, so require a number.
  @IsNumber({ allowNaN: false, allowInfinity: false })
  @IsLatitude()
  latitude!: number;

  @IsNumber({ allowNaN: false, allowInfinity: false })
  @IsLongitude()
  longitude!: number;

  /** Reported by the phone, in metres. Very coarse readings are refused. */
  @IsNumber({ allowNaN: false, allowInfinity: false })
  @Min(0.1)
  @Max(5000, {
    message:
      'The location is not accurate enough. Move to an open place and try again',
  })
  accuracyMeters!: number;
}

export class SocietySetupCompleteDto extends SocietySetupVerifyDto {
  @IsOptional()
  @IsObject()
  @ValidateNested()
  @Type(() => CapturedLocationDto)
  location?: CapturedLocationDto;
}
