import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import {
  IsArray,
  IsObject,
  IsOptional,
  IsString,
} from 'class-validator';
import { AuthUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { LeadsService } from './leads.service';

class UpsertLeadDto {
  @IsOptional() @IsString() name?: string;
  @IsOptional() @IsString() businessName?: string;
  @IsOptional() @IsString() phone?: string;
  @IsOptional() @IsString() email?: string;
  @IsOptional() @IsString() city?: string;
  @IsOptional() @IsString() state?: string;
  @IsOptional() @IsString() source?: string;
  @IsOptional() @IsString() status?: string;
  @IsOptional() @IsObject() metadata?: Record<string, any>;
  @IsOptional() @IsString() assignedToId?: string;
}

class AssignLeadDto {
  @IsString() assigneeId!: string;
}

class BulkAssignDto {
  @IsArray() @IsString({ each: true }) leadIds!: string[];
  @IsString() assigneeId!: string;
}

class LeadCommentDto {
  @IsString() message!: string;
}

@ApiTags('Leads')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('leads')
export class LeadsController {
  constructor(private readonly leadsService: LeadsService) {}

  @Get()
  list(
    @Req() req: { user: AuthUser },
    @Query('status') status?: string,
    @Query('source') source?: string,
    @Query('assignedUserId') assignedUserId?: string,
    @Query('unassignedOnly') unassignedOnly?: string,
    @Query('search') search?: string,
    @Query('page') page?: number,
    @Query('limit') limit?: number,
  ) {
    return this.leadsService.list(req.user, {
      status,
      source,
      assignedUserId,
      unassignedOnly: unassignedOnly === 'true',
      search,
      page,
      limit,
    });
  }

  @Get('summary')
  summary(@Req() req: { user: AuthUser }) {
    return this.leadsService.summary(req.user);
  }

  @Get('assignees')
  assignees(@Req() req: { user: AuthUser }) {
    return this.leadsService.assignees(req.user);
  }

  @Get(':id')
  findOne(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.leadsService.findOne(req.user, id);
  }

  @Post()
  create(@Req() req: { user: AuthUser }, @Body() dto: UpsertLeadDto) {
    return this.leadsService.create(req.user, dto);
  }

  @Patch(':id')
  update(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: UpsertLeadDto,
  ) {
    return this.leadsService.update(req.user, id, dto);
  }

  @Patch(':id/assign')
  assign(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: AssignLeadDto,
  ) {
    return this.leadsService.assign(req.user, id, dto.assigneeId);
  }

  @Post('assign-bulk')
  assignBulk(@Req() req: { user: AuthUser }, @Body() dto: BulkAssignDto) {
    return this.leadsService.assignBulk(req.user, dto.leadIds, dto.assigneeId);
  }

  @Post(':id/comments')
  addComment(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: LeadCommentDto,
  ) {
    return this.leadsService.addComment(req.user, id, dto.message);
  }

  @Delete(':id')
  remove(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.leadsService.remove(req.user, id);
  }
}
