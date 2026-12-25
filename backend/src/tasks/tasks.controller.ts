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
import { TaskPriority, TaskStatus } from '@prisma/client';
import { IsDateString, IsEnum, IsOptional, IsString } from 'class-validator';
import { AuthUser } from '../auth/auth.types';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { TasksService } from './tasks.service';

class CreateTaskDto {
  @IsString() title!: string;
  @IsOptional() @IsString() description?: string;
  @IsOptional() @IsString() category?: string;
  @IsOptional() @IsString() linkedModule?: string;
  @IsOptional() @IsString() linkedEntityRef?: string;
  @IsOptional() @IsEnum(TaskPriority) priority?: TaskPriority;
  @IsDateString() dueDate!: string;
  @IsString() assignedToId!: string;
}

class UpdateTaskStatusDto {
  @IsEnum(TaskStatus) status!: TaskStatus;
  @IsOptional() @IsString() completionNote?: string;
}

class ReassignTaskDto {
  @IsString() assignedToId!: string;
}

class TaskCommentDto {
  @IsString() message!: string;
}

@ApiTags('Tasks')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('tasks')
export class TasksController {
  constructor(private readonly tasksService: TasksService) {}

  @Get()
  list(
    @Req() req: { user: AuthUser },
    @Query('status') status?: TaskStatus,
    @Query('search') search?: string,
    @Query('linkedModule') linkedModule?: string,
    @Query('page') page?: string,
    @Query('limit') limit?: string,
  ) {
    return this.tasksService.list(req.user, {
      status,
      search,
      linkedModule,
      page: page !== undefined ? Number(page) : undefined,
      limit: limit !== undefined ? Number(limit) : undefined,
    });
  }

  @Get(':id')
  findOne(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.tasksService.findOne(req.user, id);
  }

  @Post()
  create(@Req() req: { user: AuthUser }, @Body() dto: CreateTaskDto) {
    return this.tasksService.create(req.user, dto);
  }

  @Patch(':id/status')
  updateStatus(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: UpdateTaskStatusDto,
  ) {
    return this.tasksService.updateStatus(
      req.user,
      id,
      dto.status,
      dto.completionNote,
    );
  }

  @Patch(':id/assign')
  reassign(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: ReassignTaskDto,
  ) {
    return this.tasksService.reassign(req.user, id, dto.assignedToId);
  }

  @Post(':id/comments')
  addComment(
    @Req() req: { user: AuthUser },
    @Param('id') id: string,
    @Body() dto: TaskCommentDto,
  ) {
    return this.tasksService.addComment(req.user, id, dto.message);
  }

  @Delete(':id')
  remove(@Req() req: { user: AuthUser }, @Param('id') id: string) {
    return this.tasksService.remove(req.user, id);
  }
}
